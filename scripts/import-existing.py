#!/usr/bin/env python3
"""Generate Terraform import blocks for Azure resources that already exist.

The situation this solves: you land on a project where everything was built by hand
in the portal, and you need it under Terraform without deleting and recreating it.

Uses Terraform's native `import` blocks (1.5+) plus `-generate-config-out`, which is
much less error-prone than hand-writing `terraform import` commands: the import blocks
live in version control, they are visible in the plan before anything happens, and
Terraform writes the initial HCL for you from the real resource state.

Read-only with respect to Azure. It writes local files only.

Usage
-----
  # See what is importable in a resource group
  python scripts/import-existing.py --resource-group rg-legacy --dry-run

  # Write import blocks into a working directory
  python scripts/import-existing.py --resource-group rg-legacy --out-dir ./import-work

  # Only certain types
  python scripts/import-existing.py --resource-group rg-legacy --type storage --type vault

  # Emit classic CLI commands instead of import blocks
  python scripts/import-existing.py --resource-group rg-legacy --format commands

Then the workflow
-----------------
  cd import-work
  terraform init
  terraform plan -generate-config-out=generated.tf   # Terraform writes the HCL
  # Review generated.tf, move what you want into a module call, re-plan until clean.
  terraform plan                                     # must show 0 to add, 0 to destroy

A clean plan after import means state matches reality. Anything still showing as a
change is a real difference between the resource and your configuration -- resolve it
by editing config, never by deleting the resource.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import shutil
import subprocess
import sys

# Azure resource type -> azurerm Terraform resource type.
#
# Only types with a sane 1:1 import mapping are listed. Types deliberately omitted:
#   - Subnets, NSG rules and role assignments, which are sub-resources this repo
#     manages inside a parent module; importing them standalone fights that.
#   - Anything with a composite or non-obvious ID format.
TYPE_MAP = {
    "microsoft.resources/resourcegroups": "azurerm_resource_group",
    "microsoft.network/virtualnetworks": "azurerm_virtual_network",
    "microsoft.network/networksecuritygroups": "azurerm_network_security_group",
    "microsoft.network/routetables": "azurerm_route_table",
    "microsoft.network/natgateways": "azurerm_nat_gateway",
    "microsoft.network/publicipaddresses": "azurerm_public_ip",
    "microsoft.network/networkinterfaces": "azurerm_network_interface",
    "microsoft.network/bastionhosts": "azurerm_bastion_host",
    "microsoft.network/applicationgateways": "azurerm_application_gateway",
    "microsoft.network/privateendpoints": "azurerm_private_endpoint",
    "microsoft.network/privatednszones": "azurerm_private_dns_zone",
    "microsoft.network/loadbalancers": "azurerm_lb",
    "microsoft.keyvault/vaults": "azurerm_key_vault",
    "microsoft.storage/storageaccounts": "azurerm_storage_account",
    "microsoft.operationalinsights/workspaces": "azurerm_log_analytics_workspace",
    "microsoft.insights/components": "azurerm_application_insights",
    "microsoft.compute/virtualmachines": None,  # resolved to linux/windows at runtime
    "microsoft.compute/virtualmachinescalesets": "azurerm_linux_virtual_machine_scale_set",
    "microsoft.compute/disks": "azurerm_managed_disk",
    "microsoft.compute/availabilitysets": "azurerm_availability_set",
    "microsoft.containerservice/managedclusters": "azurerm_kubernetes_cluster",
    "microsoft.containerregistry/registries": "azurerm_container_registry",
    "microsoft.web/serverfarms": "azurerm_service_plan",
    "microsoft.web/sites": None,  # resolved to web app vs function app at runtime
    "microsoft.app/managedenvironments": "azurerm_container_app_environment",
    "microsoft.app/containerapps": "azurerm_container_app",
    "microsoft.dbforpostgresql/flexibleservers": "azurerm_postgresql_flexible_server",
    "microsoft.dbformysql/flexibleservers": "azurerm_mysql_flexible_server",
    "microsoft.sql/servers": "azurerm_mssql_server",
    "microsoft.documentdb/databaseaccounts": "azurerm_cosmosdb_account",
    "microsoft.cache/redis": "azurerm_redis_cache",
    "microsoft.eventhub/namespaces": "azurerm_eventhub_namespace",
    "microsoft.servicebus/namespaces": "azurerm_servicebus_namespace",
    "microsoft.cognitiveservices/accounts": "azurerm_cognitive_account",
    "microsoft.search/searchservices": "azurerm_search_service",
    "microsoft.managedidentity/userassignedidentities": "azurerm_user_assigned_identity",
    "microsoft.machinelearningservices/workspaces": "azurerm_ai_foundry",
}

# Sub-resource types this repo manages inside a parent module, with the reason.
MANAGED_INSIDE_PARENT = {
    "microsoft.network/virtualnetworks/subnets": "managed by modules/virtual-network",
    "microsoft.authorization/roleassignments": "managed by modules/role-assignment",
    "microsoft.insights/diagnosticsettings": "managed inside each module",
}


def az(*args, default=None):
    cmd = ["az", *args, "--only-show-errors", "--output", "json"]
    try:
        result = subprocess.run(cmd, capture_output=True, text=True, timeout=180)
    except (subprocess.TimeoutExpired, FileNotFoundError):
        return default
    if result.returncode != 0 or not result.stdout.strip():
        return default
    try:
        return json.loads(result.stdout)
    except json.JSONDecodeError:
        return default


def sanitise(name: str) -> str:
    """Turn an Azure resource name into a valid Terraform identifier."""
    ident = re.sub(r"[^A-Za-z0-9_]", "_", name).strip("_").lower()
    if not ident or ident[0].isdigit():
        ident = f"r_{ident}"
    return ident


def resolve_type(resource: dict) -> tuple[str | None, str | None]:
    """Return (terraform_type, skip_reason)."""
    azure_type = (resource.get("type") or "").lower()

    if azure_type in MANAGED_INSIDE_PARENT:
        return None, MANAGED_INSIDE_PARENT[azure_type]

    if azure_type not in TYPE_MAP:
        return None, "no import mapping (add one to TYPE_MAP, or use /az-module)"

    tf_type = TYPE_MAP[azure_type]

    # Types needing a runtime decision.
    if azure_type == "microsoft.compute/virtualmachines":
        detail = az("vm", "show", "--ids", resource["id"], default={}) or {}
        os_profile = detail.get("storageProfile", {}).get("osDisk", {}).get("osType", "")
        if os_profile.lower() == "windows":
            return "azurerm_windows_virtual_machine", None
        return "azurerm_linux_virtual_machine", None

    if azure_type == "microsoft.web/sites":
        kind = (resource.get("kind") or "").lower()
        if "functionapp" in kind:
            return ("azurerm_windows_function_app" if "windows" in kind else "azurerm_linux_function_app"), None
        return ("azurerm_windows_web_app" if "windows" in kind else "azurerm_linux_web_app"), None

    return tf_type, None


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate Terraform import blocks for existing Azure resources.",
    )
    parser.add_argument("--resource-group", action="append", required=True,
                        help="Resource group to scan. Repeatable.")
    parser.add_argument("--subscription", help="Subscription ID. Defaults to current.")
    parser.add_argument("--type", action="append", default=[],
                        help="Substring filter on the Azure type, e.g. storage, vault. Repeatable.")
    parser.add_argument("--out-dir", default="import-work",
                        help="Directory to write into (default: import-work).")
    parser.add_argument("--format", choices=["blocks", "commands"], default="blocks",
                        help="import blocks (default, recommended) or terraform import commands.")
    parser.add_argument("--dry-run", action="store_true", help="Print what would be generated only.")
    args = parser.parse_args()

    if shutil.which("az") is None:
        sys.exit("Azure CLI (az) not found on PATH.")
    if not az("account", "show"):
        sys.exit("Not signed in to Azure. Run: az login")

    if args.subscription:
        subprocess.run(["az", "account", "set", "--subscription", args.subscription], check=True)

    sub_id = az("account", "show", default={}).get("id", "")

    importable: list[tuple[str, str, str, str]] = []  # (tf_type, ident, azure_id, azure_name)
    skipped: list[tuple[str, str]] = []

    for group in args.resource_group:
        resources = az("resource", "list", "--resource-group", group, default=[]) or []

        # The resource group itself is worth importing first: everything else is
        # inside it, and Terraform needs it in state before it can own the contents.
        group_detail = az("group", "show", "--name", group, default=None)
        if group_detail:
            resources = [{
                "id": group_detail["id"],
                "name": group_detail["name"],
                "type": "Microsoft.Resources/resourceGroups",
            }] + resources

        for resource in resources:
            azure_type = (resource.get("type") or "").lower()

            if args.type and not any(t.lower() in azure_type for t in args.type):
                continue

            tf_type, reason = resolve_type(resource)
            if tf_type is None:
                skipped.append((resource.get("name", "?"), f"{resource.get('type','?')} -- {reason}"))
                continue

            importable.append((tf_type, sanitise(resource["name"]), resource["id"], resource["name"]))

    # De-duplicate Terraform addresses.
    seen: dict[str, int] = {}
    deduped = []
    for tf_type, ident, azure_id, azure_name in importable:
        address = f"{tf_type}.{ident}"
        if address in seen:
            seen[address] += 1
            ident = f"{ident}_{seen[address]}"
        else:
            seen[address] = 1
        deduped.append((tf_type, ident, azure_id, azure_name))
    importable = deduped

    print(f"Importable: {len(importable)} resource(s)")
    print(f"Skipped:    {len(skipped)} resource(s)\n")

    if skipped:
        print("Skipped (and why):")
        for name, reason in skipped[:30]:
            print(f"  {name:40s} {reason}")
        print()

    if not importable:
        print("Nothing to import. Try relaxing --type, or check the resource group name.")
        return 0

    print("Will import:")
    for tf_type, ident, _azure_id, azure_name in importable:
        print(f"  {tf_type}.{ident:30s} <- {azure_name}")
    print()

    if args.dry_run:
        print("Dry run: no files written.")
        return 0

    os.makedirs(args.out_dir, exist_ok=True)

    if args.format == "commands":
        script_path = os.path.join(args.out_dir, "import-commands.sh")
        with open(script_path, "w", encoding="utf-8", newline="\n") as handle:
            handle.write("#!/usr/bin/env bash\n")
            handle.write("# Classic terraform import commands.\n")
            handle.write("# Prefer the import-block form: it is reviewable and idempotent.\n")
            handle.write("set -euo pipefail\n\n")
            for tf_type, ident, azure_id, azure_name in importable:
                handle.write(f'# {azure_name}\n')
                handle.write(f"terraform import '{tf_type}.{ident}' '{azure_id}'\n\n")
        os.chmod(script_path, 0o755)
        print(f"Wrote {script_path}")
        return 0

    # --- import blocks ---
    imports_path = os.path.join(args.out_dir, "imports.tf")
    with open(imports_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(
            "# Terraform import blocks, generated by scripts/import-existing.py\n"
            "#\n"
            "# Workflow:\n"
            "#   terraform init\n"
            "#   terraform plan -generate-config-out=generated.tf\n"
            "#   # review generated.tf, then fold it into module calls\n"
            "#   terraform plan   # must show 0 to add, 0 to change, 0 to destroy\n"
            "#\n"
            "# Delete an import block once its resource is in state; leaving it is harmless\n"
            "# but noisy. Never resolve a post-import diff by deleting the Azure resource --\n"
            "# fix the configuration to match reality instead.\n"
        )
        for tf_type, ident, azure_id, azure_name in importable:
            handle.write(f"\n# {azure_name}\n")
            handle.write("import {\n")
            handle.write(f"  to = {tf_type}.{ident}\n")
            handle.write(f'  id = "{azure_id}"\n')
            handle.write("}\n")

    providers_path = os.path.join(args.out_dir, "providers.tf")
    if not os.path.exists(providers_path):
        with open(providers_path, "w", encoding="utf-8", newline="\n") as handle:
            handle.write(
                "terraform {\n"
                '  required_version = ">= 1.9"\n\n'
                "  required_providers {\n"
                "    azurerm = {\n"
                '      source  = "hashicorp/azurerm"\n'
                '      version = ">= 4.0, < 5.0"\n'
                "    }\n"
                "  }\n"
                "}\n\n"
                "provider \"azurerm\" {\n"
                f'  subscription_id = "{sub_id}"\n\n'
                "  features {}\n"
                "}\n"
            )

    readme_path = os.path.join(args.out_dir, "README.md")
    with open(readme_path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(
            "# Import workspace\n\n"
            f"Generated for {len(importable)} resource(s) from: "
            f"{', '.join(args.resource_group)}\n\n"
            "## Steps\n\n"
            "```bash\n"
            "terraform init\n\n"
            "# Terraform reads the real resources and writes matching HCL.\n"
            "terraform plan -generate-config-out=generated.tf\n\n"
            "# Review generated.tf. It is verbose and includes read-only fields --\n"
            "# treat it as a starting point, not the final configuration.\n\n"
            "# Re-plan until clean:\n"
            "terraform plan\n"
            "```\n\n"
            "A clean plan (0 to add, 0 to change, 0 to destroy) means state matches Azure.\n\n"
            "## Then move to modules\n\n"
            "`generated.tf` gives you flat resources. To adopt this repo's structure, replace\n"
            "them with module calls and use `moved` blocks so state follows:\n\n"
            "```hcl\n"
            "moved {\n"
            "  from = azurerm_storage_account.stlegacydata\n"
            "  to   = module.storage.azurerm_storage_account.this\n"
            "}\n"
            "```\n\n"
            "Do this one resource at a time, planning between each. `moved` blocks change\n"
            "state addresses without touching Azure, so a mistake is recoverable.\n\n"
            "## Rules\n\n"
            "- Never fix a post-import diff by deleting the Azure resource.\n"
            "- A diff means your config differs from reality; change the config.\n"
            "- Import the resource group before its contents.\n"
            "- Sub-resources (subnets, NSG rules, role assignments) are managed inside their\n"
            "  parent module in this repo, so they are deliberately not imported standalone.\n"
        )

    print(f"Wrote {imports_path}")
    print(f"Wrote {providers_path}")
    print(f"Wrote {readme_path}")
    print()
    print("Next:")
    print(f"  cd {args.out_dir}")
    print("  terraform init")
    print("  terraform plan -generate-config-out=generated.tf")

    return 0


if __name__ == "__main__":
    sys.exit(main())
