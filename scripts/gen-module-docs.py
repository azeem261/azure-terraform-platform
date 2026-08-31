#!/usr/bin/env python3
"""Generate a README.md for every module and stack from its own HCL.

The point is that a module should be liftable: someone should be able to copy one
directory into an unrelated repo and know how to use it without reading this one.

Rather than depending on terraform-docs being installed, this parses the HCL directly
and produces the same shape of output, plus a usage example built from the module's
actual required inputs and the leading comment block in main.tf (which is where each
module explains its opinions and traps).

Idempotent: run it after changing any variable or output.

Usage
-----
  python scripts/gen-module-docs.py                 # all modules and stacks
  python scripts/gen-module-docs.py modules/aks     # one directory
  python scripts/gen-module-docs.py --check         # fail if any README is stale (CI)
"""

from __future__ import annotations

import argparse
import glob
import os
import re
import sys

MARKER_START = "<!-- BEGIN_GENERATED_DOCS -->"
MARKER_END = "<!-- END_GENERATED_DOCS -->"


def read(path: str) -> str:
    if not os.path.exists(path):
        return ""
    with open(path, encoding="utf-8") as handle:
        return handle.read()


def match_braces(text: str, start: int) -> int:
    """Given the index just after an opening brace, return the index of its match."""
    depth, i = 1, start
    in_string = False
    in_heredoc = False
    heredoc_tag = ""

    while i < len(text) and depth:
        # Heredocs can contain unbalanced braces, so skip over them wholesale.
        if not in_string and not in_heredoc:
            heredoc = re.match(r"<<-?([A-Z_]+)\n", text[i:])
            if heredoc:
                in_heredoc = True
                heredoc_tag = heredoc.group(1)
                i += heredoc.end()
                continue

        if in_heredoc:
            end = re.match(r"\s*" + heredoc_tag + r"\b", text[i:])
            if end:
                in_heredoc = False
                i += end.end()
                continue
            i += 1
            continue

        char = text[i]
        if char == '"' and (i == 0 or text[i - 1] != "\\"):
            in_string = not in_string
        elif not in_string:
            if char == "{":
                depth += 1
            elif char == "}":
                depth -= 1
        i += 1

    return i - 1


def extract_blocks(text: str, kind: str) -> list[tuple[str, str]]:
    """Return [(name, body)] for every `kind "name" { ... }` block."""
    out = []
    for m in re.finditer(kind + r'\s+"([^"]+)"\s*\{', text):
        end = match_braces(text, m.end())
        out.append((m.group(1), text[m.end():end]))
    return out


def field(body: str, name: str) -> str | None:
    """Extract a single-line or heredoc field value from a block body."""
    # Heredoc form
    heredoc = re.search(name + r"\s*=\s*<<-?([A-Z_]+)\n(.*?)\n\s*\1", body, re.S)
    if heredoc:
        return "\n".join(line.strip() for line in heredoc.group(2).split("\n")).strip()

    # Quoted single line
    quoted = re.search(name + r'\s*=\s*"((?:[^"\\]|\\.)*)"', body)
    if quoted:
        return quoted.group(1).replace('\\"', '"')

    # Bare value, possibly multi-line (types, object defaults)
    bare = re.search(name + r"\s*=\s*(.+)", body)
    if bare:
        value = bare.group(1).strip()
        # Balance brackets across lines for object/map types.
        if value.count("(") > value.count(")") or value.count("{") > value.count("}") or value.count("[") > value.count("]"):
            start = bare.start(1)
            depth = 0
            i = start
            while i < len(body):
                if body[i] in "({[":
                    depth += 1
                elif body[i] in ")}]":
                    depth -= 1
                    if depth == 0:
                        i += 1
                        break
                i += 1
            value = body[start:i].strip()
        return value
    return None


def collapse(value: str | None, limit: int = 60) -> str:
    if value is None:
        return ""
    flat = re.sub(r"\s+", " ", value).strip()
    if len(flat) > limit:
        flat = flat[: limit - 3] + "..."
    return f"`{flat}`"


def leading_comment(main_tf: str) -> str:
    """The comment block at the top of main.tf, which explains the module's opinions."""
    lines = []
    for line in main_tf.split("\n"):
        stripped = line.strip()
        if stripped.startswith("#"):
            lines.append(stripped.lstrip("#").strip())
        elif not stripped and lines:
            lines.append("")
        elif lines:
            break
        elif stripped:
            break
    # Drop a trailing blank run.
    while lines and not lines[-1]:
        lines.pop()
    return "\n".join(lines)


def resources_created(text: str) -> list[str]:
    found = sorted({m.group(1) for m in re.finditer(r'resource\s+"(azurerm_[a-z0-9_]+|time_[a-z_]+|tls_[a-z_]+|random_[a-z_]+)"', text)})
    return found


def modules_used(text: str) -> list[str]:
    return sorted({m.group(1).split("/")[-1] for m in re.finditer(r'source\s*=\s*"(\.\./\.\./[^"]+)"', text)})


def build_usage(dir_name: str, kind: str, variables: list[tuple[str, dict]]) -> str:
    """A copy-pasteable call using only the required inputs."""
    required = [(n, v) for n, v in variables if v["required"]]

    label = "example" if kind == "modules" else dir_name.replace("-", "_")
    lines = [f'module "{label}" {{', f'  source = "./{kind}/{dir_name}"', ""]

    if not required:
        lines.append("  # Every input has a default; override what you need.")
    for name, spec in required:
        vtype = spec["type"] or "string"
        if vtype.startswith("list"):
            placeholder = "[]"
        elif vtype.startswith("map") or vtype.startswith("object"):
            placeholder = "{}"
        elif vtype == "number":
            placeholder = "0"
        elif vtype == "bool":
            placeholder = "false"
        else:
            placeholder = '"..."'
        lines.append(f"  {name} = {placeholder}")

    lines.append("}")
    return "\n".join(lines)


def generate(directory: str) -> str:
    # Normalise separators, then look at the parent directory name. Paths arrive as
    # either "modules/aks" or an absolute path, so compare the parent, not a substring.
    normalised = directory.replace(os.sep, "/").rstrip("/")
    parent = os.path.basename(os.path.dirname(normalised))
    kind = "modules" if parent == "modules" else "stacks"
    name = os.path.basename(normalised)

    main_tf = read(os.path.join(directory, "main.tf"))
    all_tf = "".join(
        read(f) for f in sorted(glob.glob(os.path.join(directory, "*.tf")))
    )

    variables = []
    for var_name, body in extract_blocks(all_tf, "variable"):
        vtype = field(body, "type")
        default = field(body, "default")
        variables.append((var_name, {
            "description": field(body, "description") or "",
            "type": vtype,
            "default": default,
            "required": default is None,
            "sensitive": "sensitive   = true" in body or "sensitive = true" in body,
        }))

    outputs = []
    for out_name, body in extract_blocks(all_tf, "output"):
        outputs.append((out_name, {
            "description": field(body, "description") or "",
            "sensitive": "sensitive   = true" in body or "sensitive = true" in body,
        }))

    variables.sort(key=lambda v: (not v[1]["required"], v[0]))
    outputs.sort(key=lambda o: o[0])

    lines: list[str] = []
    lines.append(f"# {name}")
    lines.append("")

    overview = leading_comment(main_tf)
    if overview:
        lines.append(overview)
        lines.append("")

    lines.append(MARKER_START)
    lines.append("")
    lines.append("## Usage")
    lines.append("")
    lines.append("```hcl")
    lines.append(build_usage(name, kind, variables))
    lines.append("```")
    lines.append("")

    created = resources_created(all_tf)
    if created:
        lines.append("## Resources")
        lines.append("")
        for resource in created:
            lines.append(f"- `{resource}`")
        lines.append("")

    used = modules_used(all_tf)
    if used:
        lines.append("## Modules used")
        lines.append("")
        for module in used:
            lines.append(f"- [`{module}`](../../modules/{module})")
        lines.append("")

    lines.append("## Inputs")
    lines.append("")
    required_vars = [(n, s) for n, s in variables if s["required"]]
    optional_vars = [(n, s) for n, s in variables if not s["required"]]

    if required_vars:
        lines.append("### Required")
        lines.append("")
        lines.append("| Name | Type | Description |")
        lines.append("|---|---|---|")
        for var_name, spec in required_vars:
            desc = spec["description"].split("\n")[0]
            lines.append(f"| `{var_name}` | {collapse(spec['type'], 40)} | {desc} |")
        lines.append("")

    if optional_vars:
        lines.append("### Optional")
        lines.append("")
        lines.append("| Name | Type | Default | Description |")
        lines.append("|---|---|---|---|")
        for var_name, spec in optional_vars:
            desc = spec["description"].split("\n")[0]
            marker = " **(sensitive)**" if spec["sensitive"] else ""
            lines.append(
                f"| `{var_name}` | {collapse(spec['type'], 40)} | {collapse(spec['default'], 30)} | {desc}{marker} |"
            )
        lines.append("")

    lines.append("## Outputs")
    lines.append("")
    if outputs:
        lines.append("| Name | Description |")
        lines.append("|---|---|")
        for out_name, spec in outputs:
            desc = spec["description"].split("\n")[0]
            marker = " **(sensitive)**" if spec["sensitive"] else ""
            lines.append(f"| `{out_name}` | {desc}{marker} |")
    else:
        lines.append("_None._")
    lines.append("")

    lines.append(MARKER_END)
    lines.append("")
    lines.append(
        "_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, "
        "not this file, then re-run it._"
    )
    lines.append("")

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate module and stack READMEs from HCL.")
    parser.add_argument("directories", nargs="*", help="Directories to document. Default: all modules and stacks.")
    parser.add_argument("--check", action="store_true", help="Exit non-zero if any README is out of date.")
    args = parser.parse_args()

    targets = args.directories or sorted(glob.glob("modules/*/") + glob.glob("stacks/*/"))

    stale, written = [], []
    for directory in targets:
        directory = directory.rstrip("/\\")
        if not os.path.exists(os.path.join(directory, "main.tf")):
            continue

        content = generate(directory)
        readme = os.path.join(directory, "README.md")
        existing = read(readme)

        if existing == content:
            continue

        if args.check:
            stale.append(readme)
        else:
            with open(readme, "w", encoding="utf-8", newline="\n") as handle:
                handle.write(content)
            written.append(readme)

    if args.check:
        if stale:
            print(f"{len(stale)} README(s) out of date:")
            for path in stale:
                print(f"  {path}")
            print("\nRegenerate with: python scripts/gen-module-docs.py")
            return 1
        print("All READMEs up to date.")
        return 0

    print(f"Wrote {len(written)} README(s).")
    for path in written[:60]:
        print(f"  {path}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
