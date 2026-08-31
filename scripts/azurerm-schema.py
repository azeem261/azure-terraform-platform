#!/usr/bin/env python3
"""Query the azurerm provider schema instead of guessing attribute names.

The azurerm provider renames arguments between major versions, moves nested blocks to
typed attributes, and deprecates whole resources. Writing HCL from memory and finding
out at `terraform validate` is slow; asking the provider directly is instant.

This is the fastest way to answer:
  - does this resource exist in the version we pin?
  - is `foo` a block or an attribute, and what is its exact type?
  - what are the required arguments?
  - has it been renamed or deprecated?

Usage
-----
  # Build (or refresh) the schema cache. Run once, or after changing provider pins.
  python scripts/azurerm-schema.py refresh

  # Find resources by regex
  python scripts/azurerm-schema.py list 'kubernetes|container_registry'

  # Show a resource's arguments; [req] marks required ones
  python scripts/azurerm-schema.py attrs azurerm_kubernetes_cluster
  python scripts/azurerm-schema.py attrs azurerm_kubernetes_cluster --depth 1

  # Search within one resource
  python scripts/azurerm-schema.py grep azurerm_storage_account 'tls|https|public'

  # Print the exact type of one attribute (block vs typed attribute matters)
  python scripts/azurerm-schema.py type azurerm_container_registry network_rule_set

  # Show deprecation notices
  python scripts/azurerm-schema.py deprecated 'ai_|cognitive'

Notes
-----
`type` is the command to reach for when a `dynamic` block fails with "Unsupported
argument". In azurerm 4.x several former blocks (container registry's
network_rule_set, Event Hubs' network_rulesets) are typed list-of-object attributes,
which must be assigned a value rather than declared as a dynamic block.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CACHE_PATH = REPO_ROOT / ".azurerm-schema-cache.json"

PROBE_CONFIG = """terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "%s"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = ">= 3.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.6"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0"
    }
    time = {
      source  = "hashicorp/time"
      version = ">= 0.11"
    }
  }
}

provider "azurerm" {
  features {}
}
"""


def detect_provider_constraint() -> str:
    """Read the azurerm version constraint the repo actually pins."""
    versions_file = REPO_ROOT / "modules" / "resource-group" / "versions.tf"
    if versions_file.exists():
        text = versions_file.read_text(encoding="utf-8")
        match = re.search(r'source\s*=\s*"hashicorp/azurerm"\s*\n\s*version\s*=\s*"([^"]+)"', text)
        if match:
            return match.group(1)
    return ">= 4.0, < 5.0"


def refresh_cache(constraint: str | None = None) -> Path:
    """Run terraform providers schema in a throwaway directory and cache the result."""
    if shutil.which("terraform") is None:
        sys.exit("terraform not found on PATH.")

    constraint = constraint or detect_provider_constraint()
    print(f"Resolving azurerm {constraint} ...", file=sys.stderr)

    with tempfile.TemporaryDirectory() as tmp:
        (Path(tmp) / "main.tf").write_text(PROBE_CONFIG % constraint, encoding="utf-8")

        init = subprocess.run(
            ["terraform", f"-chdir={tmp}", "init", "-upgrade", "-no-color"],
            capture_output=True,
            text=True,
        )
        if init.returncode != 0:
            sys.exit(f"terraform init failed:\n{init.stdout}\n{init.stderr}")

        for line in init.stdout.splitlines():
            if "Installed" in line or "using" in line:
                print(f"  {line.strip()}", file=sys.stderr)

        dump = subprocess.run(
            ["terraform", f"-chdir={tmp}", "providers", "schema", "-json"],
            capture_output=True,
            text=True,
        )
        if dump.returncode != 0:
            sys.exit(f"terraform providers schema failed:\n{dump.stderr}")

        CACHE_PATH.write_text(dump.stdout, encoding="utf-8")

    size_mb = CACHE_PATH.stat().st_size / (1024 * 1024)
    print(f"Cached schema at {CACHE_PATH.name} ({size_mb:.1f} MB)", file=sys.stderr)
    return CACHE_PATH


def load_schema() -> dict:
    if not CACHE_PATH.exists():
        print("No schema cache found; building it now.", file=sys.stderr)
        refresh_cache()
    with CACHE_PATH.open(encoding="utf-8") as handle:
        return json.load(handle)


def collect(schema: dict, kind: str) -> dict:
    """Flatten provider_schemas into {name: schema} for resources or data sources."""
    key = "resource_schemas" if kind == "resource" else "data_source_schemas"
    out: dict[str, dict] = {}
    for provider in schema.get("provider_schemas", {}).values():
        out.update(provider.get(key) or {})
    return out


def walk(block: dict, prefix: str = "") -> list[str]:
    """Render a block's attributes and nested blocks as indented lines."""
    lines: list[str] = []

    for name, spec in sorted((block.get("attributes") or {}).items()):
        flags = []
        if spec.get("required"):
            flags.append("req")
        if spec.get("computed") and not spec.get("optional"):
            flags.append("read-only")
        if spec.get("deprecated"):
            flags.append("DEPRECATED")
        suffix = f"  [{', '.join(flags)}]" if flags else ""
        lines.append(f"{prefix}{name}{suffix}")

    for name, spec in sorted((block.get("block_types") or {}).items()):
        flags = ["block"]
        if spec.get("min_items"):
            flags.append("req")
        nesting = spec.get("nesting_mode")
        if nesting:
            flags.append(nesting.lower())
        lines.append(f"{prefix}{name} {{}}  [{', '.join(flags)}]")
        lines.extend(walk(spec.get("block", {}), prefix + "    "))

    return lines


def cmd_list(args, schema):
    resources = collect(schema, args.kind)
    pattern = re.compile(args.pattern, re.IGNORECASE)
    matches = sorted(name for name in resources if pattern.search(name))
    if not matches:
        print(f"No {args.kind}s match /{args.pattern}/")
        return 1
    for name in matches:
        deprecated = " (DEPRECATED)" if resources[name]["block"].get("deprecated") else ""
        print(f"{name}{deprecated}")
    print(f"\n{len(matches)} match(es)")
    return 0


def cmd_attrs(args, schema):
    resources = collect(schema, args.kind)
    if args.resource not in resources:
        near = [n for n in resources if args.resource.replace("azurerm_", "") in n][:10]
        print(f"{args.resource} not found in this provider version.")
        if near:
            print("\nDid you mean:")
            for name in near:
                print(f"  {name}")
        return 1

    block = resources[args.resource]["block"]
    if block.get("deprecated"):
        print(f"!! {args.resource} is DEPRECATED in this provider version.\n")

    for line in walk(block):
        depth = (len(line) - len(line.lstrip())) // 4
        if depth < args.depth:
            print(line)
    return 0


def cmd_grep(args, schema):
    resources = collect(schema, args.kind)
    if args.resource not in resources:
        print(f"{args.resource} not found.")
        return 1
    pattern = re.compile(args.pattern, re.IGNORECASE)
    hits = [line for line in walk(resources[args.resource]["block"]) if pattern.search(line)]
    if not hits:
        print(f"Nothing in {args.resource} matches /{args.pattern}/")
        return 1
    print("\n".join(hits))
    return 0


def cmd_type(args, schema):
    resources = collect(schema, args.kind)
    if args.resource not in resources:
        print(f"{args.resource} not found.")
        return 1

    block = resources[args.resource]["block"]
    attributes = block.get("attributes") or {}
    blocks = block.get("block_types") or {}

    if args.attribute in blocks:
        spec = blocks[args.attribute]
        print(f"{args.attribute} is a NESTED BLOCK (nesting: {spec.get('nesting_mode')}).")
        print("Declare it as a block, and use `dynamic` to make it conditional:\n")
        print(f'  dynamic "{args.attribute}" {{')
        print("    for_each = <condition> ? [1] : []\n")
        print("    content {")
        print("      ...")
        print("    }")
        print("  }")
        return 0

    if args.attribute in attributes:
        spec = attributes[args.attribute]
        print(f"{args.attribute} is a TYPED ATTRIBUTE.")
        print(f"  required : {bool(spec.get('required'))}")
        print(f"  optional : {bool(spec.get('optional'))}")
        print(f"  computed : {bool(spec.get('computed'))}")
        if spec.get("deprecated"):
            print("  DEPRECATED")
        print("\n  type:")
        print("  " + json.dumps(spec.get("type"), indent=2).replace("\n", "\n  "))
        type_repr = json.dumps(spec.get("type"))
        if type_repr.startswith('["list"') or type_repr.startswith('["set"'):
            print("\nThis is a list/set of objects, NOT a block. Assign a value:\n")
            print(f"  {args.attribute} = <condition> ? [{{")
            print("    field = value")
            print("  }] : []")
        return 0

    print(f"{args.resource} has no attribute or block named '{args.attribute}'.")
    candidates = sorted(set(attributes) | set(blocks))
    close = [c for c in candidates if args.attribute.split("_")[0] in c]
    if close:
        print("\nSimilar names:")
        for name in close[:15]:
            print(f"  {name}")
    return 1


def cmd_deprecated(args, schema):
    resources = collect(schema, args.kind)
    pattern = re.compile(args.pattern, re.IGNORECASE) if args.pattern else None

    found = False
    for name in sorted(resources):
        if pattern and not pattern.search(name):
            continue
        block = resources[name]["block"]
        if block.get("deprecated"):
            print(f"{name}: RESOURCE DEPRECATED")
            found = True
            continue
        stale = [
            attr for attr, spec in (block.get("attributes") or {}).items()
            if spec.get("deprecated")
        ]
        if stale:
            print(f"{name}: {', '.join(sorted(stale))}")
            found = True

    if not found:
        print("No deprecations found for that filter.")
    return 0


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Query the azurerm provider schema.",
        formatter_class=argparse.RawDescriptionHelpFormatter,
        epilog=__doc__,
    )
    parser.add_argument(
        "--kind",
        choices=["resource", "data"],
        default="resource",
        help="Query resources (default) or data sources.",
    )
    sub = parser.add_subparsers(dest="command", required=True)

    p = sub.add_parser("refresh", help="Rebuild the schema cache.")
    p.add_argument("--constraint", help='Version constraint, e.g. "~> 4.81".')
    p.set_defaults(func=None)

    p = sub.add_parser("list", help="List resources matching a regex.")
    p.add_argument("pattern")
    p.set_defaults(func=cmd_list)

    p = sub.add_parser("attrs", help="Show a resource's arguments.")
    p.add_argument("resource")
    p.add_argument("--depth", type=int, default=99, help="Nesting depth to print.")
    p.set_defaults(func=cmd_attrs)

    p = sub.add_parser("grep", help="Search within one resource.")
    p.add_argument("resource")
    p.add_argument("pattern")
    p.set_defaults(func=cmd_grep)

    p = sub.add_parser("type", help="Show whether something is a block or typed attribute.")
    p.add_argument("resource")
    p.add_argument("attribute")
    p.set_defaults(func=cmd_type)

    p = sub.add_parser("deprecated", help="List deprecated resources and attributes.")
    p.add_argument("pattern", nargs="?")
    p.set_defaults(func=cmd_deprecated)

    args = parser.parse_args()

    if args.command == "refresh":
        refresh_cache(args.constraint)
        return 0

    return args.func(args, load_schema())


if __name__ == "__main__":
    sys.exit(main())
