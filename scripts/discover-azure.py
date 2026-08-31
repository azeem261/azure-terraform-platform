#!/usr/bin/env python3
"""Inventory an Azure subscription you did not build, and report what to look at.

Written for the first week on an unfamiliar estate. It answers the questions you
actually have on day one: what exists, what is exposed to the internet, what nobody
owns, what is costing money for nothing, and how much of it is under Terraform at all.

Read-only. Every call is a GET; nothing is created, changed or deleted.

Works anywhere Python and the Azure CLI work -- Windows, Linux, macOS, WSL -- so there
is one implementation rather than a PowerShell and a bash copy that drift apart.

Usage
-----
  python scripts/discover-azure.py                       # current subscription
  python scripts/discover-azure.py --subscription <id>
  python scripts/discover-azure.py --all-subscriptions
  python scripts/discover-azure.py --output report.md    # markdown report to a file
  python scripts/discover-azure.py --section exposure    # just one section

Sections
--------
  inventory   resource groups, resource types and counts, regions
  exposure    public IPs, open NSG rules, publicly reachable data services
  identity    privileged role assignments, service principals with subscription access
  governance  tag coverage, naming convention drift, policy assignments, locks
  waste       unattached disks and NICs, idle public IPs, empty resource groups
  terraform   what looks Terraform-managed, and where state accounts live
"""

from __future__ import annotations

import argparse
import collections
import json
import shutil
import subprocess
import sys
from typing import Any

SECTIONS = ["inventory", "exposure", "identity", "governance", "waste", "terraform"]

# Roles worth flagging when held at subscription scope.
PRIVILEGED_ROLES = {
    "Owner",
    "Contributor",
    "User Access Administrator",
    "Role Based Access Control Administrator",
}

# Tags this repo's naming module emits. Their absence is a good proxy for
# "not managed by this Terraform".
EXPECTED_TAGS = ["environment", "workload", "managedBy", "owner", "costCenter"]


def az(*args: str, default: Any = None) -> Any:
    """Run an az CLI command and parse JSON output. Returns `default` on failure."""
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


class Report:
    """Accumulates markdown, and tracks findings worth acting on."""

    def __init__(self) -> None:
        self.lines: list[str] = []
        self.findings: list[tuple[str, str]] = []  # (severity, text)

    def h(self, level: int, text: str) -> None:
        self.lines.append(f"\n{'#' * level} {text}\n")

    def p(self, text: str = "") -> None:
        self.lines.append(text)

    def bullet(self, text: str) -> None:
        self.lines.append(f"- {text}")

    def table(self, headers: list[str], rows: list[list[str]]) -> None:
        if not rows:
            self.p("_None found._")
            return
        self.p("| " + " | ".join(headers) + " |")
        self.p("|" + "|".join(["---"] * len(headers)) + "|")
        for row in rows:
            self.p("| " + " | ".join(str(c) for c in row) + " |")

    def finding(self, severity: str, text: str) -> None:
        """severity: high | medium | low"""
        self.findings.append((severity, text))

    def render(self) -> str:
        out = list(self.lines)
        if self.findings:
            order = {"high": 0, "medium": 1, "low": 2}
            ranked = sorted(self.findings, key=lambda f: order.get(f[0], 3))
            header = ["\n## What to look at first\n"]
            for severity, text in ranked:
                marker = {"high": "**[high]**", "medium": "[medium]", "low": "[low]"}[severity]
                header.append(f"- {marker} {text}")
            header.append("")
            # Put the findings immediately after the context block.
            insert_at = next((i for i, line in enumerate(out) if line.startswith("\n## ")), len(out))
            out = out[:insert_at] + header + out[insert_at:]
        return "\n".join(out)


# ---------------------------------------------------------------------------
# Sections
# ---------------------------------------------------------------------------


def section_inventory(report: Report) -> dict:
    report.h(2, "Inventory")

    groups = az("group", "list", default=[]) or []
    resources = az("resource", "list", default=[]) or []

    report.p(f"**{len(groups)}** resource groups, **{len(resources)}** resources.\n")

    by_region = collections.Counter(r.get("location", "unknown") for r in resources)
    report.h(3, "Regions")
    report.table(
        ["Region", "Resources"],
        [[region, count] for region, count in by_region.most_common()],
    )
    if len(by_region) > 3:
        report.finding(
            "low",
            f"Resources are spread across {len(by_region)} regions. Confirm that is deliberate "
            "and not drift, since cross-region traffic costs money and adds latency.",
        )

    by_type = collections.Counter(r.get("type", "unknown") for r in resources)
    report.h(3, "Resource types")
    report.table(
        ["Type", "Count"],
        [[t, c] for t, c in by_type.most_common(30)],
    )

    report.h(3, "Resource groups")
    rows = []
    counts = collections.Counter(
        (r.get("resourceGroup") or "").lower() for r in resources
    )
    for group in sorted(groups, key=lambda g: g["name"].lower()):
        count = counts.get(group["name"].lower(), 0)
        tags = group.get("tags") or {}
        rows.append([group["name"], group.get("location", ""), count, len(tags)])
    report.table(["Resource group", "Region", "Resources", "Tags"], rows)

    return {"groups": groups, "resources": resources, "by_type": by_type}


def section_exposure(report: Report) -> None:
    report.h(2, "Internet exposure")

    # --- public IPs ---
    public_ips = az("network", "public-ip", "list", default=[]) or []
    attached = [ip for ip in public_ips if ip.get("ipConfiguration") or ip.get("natGateway")]
    report.h(3, "Public IP addresses")
    report.p(f"{len(public_ips)} total, {len(attached)} attached to something.\n")
    rows = [
        [
            ip["name"],
            ip.get("ipAddress") or "unassigned",
            (ip.get("sku") or {}).get("name", ""),
            "attached" if (ip.get("ipConfiguration") or ip.get("natGateway")) else "ORPHANED",
            ip.get("resourceGroup", ""),
        ]
        for ip in public_ips
    ]
    report.table(["Name", "Address", "SKU", "State", "Resource group"], rows[:40])

    # --- NSG rules open to the internet ---
    nsgs = az("network", "nsg", "list", default=[]) or []
    open_rules = []
    for nsg in nsgs:
        for rule in nsg.get("securityRules") or []:
            if rule.get("direction") != "Inbound" or rule.get("access") != "Allow":
                continue
            sources = rule.get("sourceAddressPrefixes") or []
            if rule.get("sourceAddressPrefix"):
                sources = sources + [rule["sourceAddressPrefix"]]
            if not any(s in ("*", "0.0.0.0/0", "Internet", "any") for s in sources):
                continue
            ports = rule.get("destinationPortRanges") or []
            if rule.get("destinationPortRange"):
                ports = ports + [rule["destinationPortRange"]]
            open_rules.append(
                [nsg["name"], rule["name"], rule.get("priority"), ",".join(ports) or "*", nsg.get("resourceGroup", "")]
            )

    report.h(3, "NSG rules allowing inbound from the internet")
    report.table(["NSG", "Rule", "Priority", "Ports", "Resource group"], open_rules)

    # Management ports open to the world are the finding that matters most.
    dangerous = [r for r in open_rules if any(p in r[3].split(",") for p in ("22", "3389", "*"))]
    if dangerous:
        report.finding(
            "high",
            f"{len(dangerous)} NSG rule(s) allow SSH/RDP (or all ports) inbound from the "
            "internet. These get scanned continuously. Replace with Bastion "
            "(modules/bastion) and remove the rule.",
        )

    # --- data services reachable publicly ---
    report.h(3, "Data services with public network access")

    storage = az("storage", "account", "list", default=[]) or []
    open_storage = [
        s for s in storage
        if s.get("publicNetworkAccess") != "Disabled"
        and ((s.get("networkRuleSet") or {}).get("defaultAction") == "Allow")
    ]
    key_open_storage = [s for s in storage if s.get("allowSharedKeyAccess") is not False]
    public_blob = [s for s in storage if s.get("allowBlobPublicAccess")]

    rows = [
        [
            s["name"],
            s.get("publicNetworkAccess") or "Enabled",
            (s.get("networkRuleSet") or {}).get("defaultAction", ""),
            "yes" if s.get("allowBlobPublicAccess") else "no",
            "yes" if s.get("allowSharedKeyAccess") is not False else "no",
            s.get("minimumTlsVersion", ""),
        ]
        for s in storage
    ]
    report.p("**Storage accounts**\n")
    report.table(
        ["Name", "Public access", "Firewall default", "Anon blob", "Shared keys", "Min TLS"],
        rows[:40],
    )

    if public_blob:
        report.finding(
            "high",
            f"{len(public_blob)} storage account(s) allow anonymous blob access "
            f"({', '.join(s['name'] for s in public_blob[:5])}). Confirm each is "
            "deliberately hosting public assets.",
        )
    if open_storage:
        report.finding(
            "medium",
            f"{len(open_storage)} storage account(s) are reachable from any network with an "
            "Allow-by-default firewall. Consider private endpoints "
            "(docs/private-endpoints.md).",
        )
    if key_open_storage:
        report.finding(
            "low",
            f"{len(key_open_storage)} storage account(s) still permit shared key auth. "
            "Entra ID only removes a class of leaked-credential incident.",
        )

    # Key Vaults
    vaults = az("keyvault", "list", default=[]) or []
    vault_rows = []
    no_purge = []
    for vault in vaults:
        detail = az("keyvault", "show", "--name", vault["name"], default={}) or {}
        props = detail.get("properties") or {}
        purge = props.get("enablePurgeProtection")
        vault_rows.append(
            [
                vault["name"],
                props.get("publicNetworkAccess") or "Enabled",
                "RBAC" if props.get("enableRbacAuthorization") else "access policies",
                "yes" if purge else "NO",
                props.get("softDeleteRetentionInDays", ""),
            ]
        )
        if not purge:
            no_purge.append(vault["name"])

    report.p("\n**Key Vaults**\n")
    report.table(["Name", "Public access", "Auth model", "Purge protection", "Soft delete days"], vault_rows)

    if no_purge:
        report.finding(
            "medium",
            f"{len(no_purge)} Key Vault(s) lack purge protection "
            f"({', '.join(no_purge[:5])}). Secrets in these can be permanently destroyed.",
        )

    legacy_vaults = [v for v in vault_rows if v[2] == "access policies"]
    if legacy_vaults:
        report.finding(
            "low",
            f"{len(legacy_vaults)} Key Vault(s) still use access policies rather than RBAC. "
            "RBAC is the supported model and is far easier to audit.",
        )

    # AKS
    clusters = az("aks", "list", default=[]) or []
    if clusters:
        rows = []
        public_api = []
        for c in clusters:
            api = c.get("apiServerAccessProfile") or {}
            private = api.get("enablePrivateCluster")
            allowed = api.get("authorizedIpRanges") or []
            local_disabled = c.get("disableLocalAccounts")
            rows.append(
                [
                    c["name"],
                    c.get("kubernetesVersion", ""),
                    "private" if private else "PUBLIC",
                    len(allowed) if allowed else ("-" if private else "OPEN"),
                    "yes" if local_disabled else "no",
                    (c.get("sku") or {}).get("tier", ""),
                ]
            )
            if not private and not allowed:
                public_api.append(c["name"])

        report.p("\n**AKS clusters**\n")
        report.table(
            ["Name", "K8s version", "API server", "Authorized IPs", "Local accts disabled", "Tier"],
            rows,
        )
        if public_api:
            report.finding(
                "high",
                f"{len(public_api)} AKS cluster(s) have a public API server with no authorized "
                f"IP ranges ({', '.join(public_api[:5])}). Anyone on the internet can reach "
                "the control plane endpoint.",
            )

    # SQL and PostgreSQL
    pg = az("postgres", "flexible-server", "list", default=[]) or []
    if pg:
        rows = [
            [
                s["name"],
                s.get("version", ""),
                (s.get("network") or {}).get("publicNetworkAccess", ""),
                (s.get("sku") or {}).get("name", ""),
                (s.get("highAvailability") or {}).get("mode", "Disabled"),
                (s.get("backup") or {}).get("backupRetentionDays", ""),
            ]
            for s in pg
        ]
        report.p("\n**PostgreSQL flexible servers**\n")
        report.table(["Name", "Version", "Public access", "SKU", "HA", "Backup days"], rows)
        public_pg = [s for s in pg if (s.get("network") or {}).get("publicNetworkAccess") == "Enabled"]
        if public_pg:
            report.finding(
                "medium",
                f"{len(public_pg)} PostgreSQL server(s) allow public network access. "
                "Note that moving to private access requires rebuilding the server.",
            )


def section_identity(report: Report, subscription_id: str) -> None:
    report.h(2, "Identity and access")

    scope = f"/subscriptions/{subscription_id}"
    assignments = az("role", "assignment", "list", "--scope", scope, "--include-inherited", default=[]) or []

    privileged = [a for a in assignments if a.get("roleDefinitionName") in PRIVILEGED_ROLES]

    report.h(3, "Privileged assignments at subscription scope")
    rows = [
        [
            a.get("roleDefinitionName", ""),
            a.get("principalType", ""),
            a.get("principalName") or a.get("principalId", "")[:20],
            a.get("scope", "").replace(scope, "(subscription)"),
        ]
        for a in privileged
    ]
    report.table(["Role", "Principal type", "Principal", "Scope"], rows[:50])

    owners = [a for a in privileged if a.get("roleDefinitionName") == "Owner"]
    if len(owners) > 3:
        report.finding(
            "medium",
            f"{len(owners)} principals hold Owner at subscription scope. Owner can grant "
            "Owner; prefer Contributor plus Role Based Access Control Administrator.",
        )

    sp_owners = [
        a for a in owners
        if a.get("principalType") == "ServicePrincipal"
    ]
    if sp_owners:
        report.finding(
            "high",
            f"{len(sp_owners)} service principal(s) hold Owner at subscription scope "
            f"({', '.join((a.get('principalName') or a.get('principalId', ''))[:40] for a in sp_owners[:3])}). "
            "A compromised pipeline credential would own the subscription.",
        )

    # Orphaned assignments point at deleted principals.
    orphans = [a for a in assignments if not a.get("principalName")]
    if orphans:
        report.finding(
            "low",
            f"{len(orphans)} role assignment(s) reference a principal that no longer resolves "
            "(deleted identity). Safe to clean up.",
        )

    by_role = collections.Counter(a.get("roleDefinitionName", "") for a in assignments)
    report.h(3, "All assignments by role")
    report.table(["Role", "Count"], [[r, c] for r, c in by_role.most_common(20)])


def section_governance(report: Report, resources: list[dict]) -> None:
    report.h(2, "Governance")

    # --- tag coverage ---
    report.h(3, "Tag coverage")
    total = len(resources) or 1
    rows = []
    for tag in EXPECTED_TAGS:
        have = sum(1 for r in resources if (r.get("tags") or {}).get(tag))
        rows.append([tag, have, f"{100 * have // total}%"])
    untagged = sum(1 for r in resources if not (r.get("tags") or {}))
    report.table(["Tag", "Resources with it", "Coverage"], rows)
    report.p(f"\n**{untagged}** of {len(resources)} resources have no tags at all.")

    if untagged > total * 0.5:
        report.finding(
            "medium",
            f"{untagged} resources ({100 * untagged // total}%) carry no tags. Cost "
            "attribution and ownership are guesswork until that is fixed. This repo's "
            "naming module emits a standard tag set.",
        )

    # --- naming convention drift ---
    report.h(3, "Naming convention")
    # This repo's convention is <abbrev>-<workload>-<env>-<region>-<instance>.
    conforming = 0
    examples_off = []
    for r in resources:
        name = r.get("name", "")
        parts = name.split("-")
        if len(parts) >= 4:
            conforming += 1
        elif len(examples_off) < 10:
            examples_off.append([name, r.get("type", "").split("/")[-1], r.get("resourceGroup", "")])
    report.p(
        f"{conforming} of {len(resources)} names have 4+ dash-separated segments, "
        "which is a rough proxy for this repo's convention "
        "(`<abbrev>-<workload>-<env>-<region>-<instance>`).\n"
    )
    report.p("Examples that do not match:\n")
    report.table(["Name", "Type", "Resource group"], examples_off)

    # --- policy ---
    policies = az("policy", "assignment", "list", default=[]) or []
    report.h(3, "Policy assignments")
    rows = [
        [
            p.get("displayName") or p.get("name", ""),
            (p.get("enforcementMode") or "Default"),
            (p.get("scope") or "").split("/")[-1],
        ]
        for p in policies
    ]
    report.table(["Policy / initiative", "Enforcement", "Scope"], rows[:30])
    if not policies:
        report.finding(
            "low",
            "No policy assignments found. Azure Policy is how you stop drift at source "
            "(required tags, allowed regions, denied public IPs).",
        )

    # --- locks ---
    locks = az("lock", "list", default=[]) or []
    report.h(3, "Management locks")
    report.table(
        ["Name", "Level", "Scope"],
        [[l.get("name", ""), l.get("level", ""), (l.get("id") or "").split("/providers/")[0].split("/")[-1]] for l in locks],
    )
    if not locks:
        report.finding(
            "medium",
            "No management locks anywhere. Nothing prevents an accidental delete of a "
            "production resource group or the Terraform state account.",
        )


def section_waste(report: Report) -> None:
    report.h(2, "Likely waste")

    # Unattached managed disks
    disks = az("disk", "list", default=[]) or []
    orphan_disks = [d for d in disks if d.get("diskState") == "Unattached"]
    report.h(3, "Unattached managed disks")
    report.table(
        ["Name", "Size (GB)", "SKU", "Resource group"],
        [[d["name"], d.get("diskSizeGb", ""), (d.get("sku") or {}).get("name", ""), d.get("resourceGroup", "")] for d in orphan_disks[:30]],
    )
    if orphan_disks:
        total_gb = sum(d.get("diskSizeGb") or 0 for d in orphan_disks)
        report.finding(
            "medium",
            f"{len(orphan_disks)} unattached disk(s) totalling ~{total_gb} GB are billed in "
            "full. Snapshot then delete anything genuinely unused.",
        )

    # Orphaned NICs
    nics = az("network", "nic", "list", default=[]) or []
    orphan_nics = [n for n in nics if not n.get("virtualMachine")]
    report.h(3, "Network interfaces not attached to a VM")
    report.table(
        ["Name", "Resource group"],
        [[n["name"], n.get("resourceGroup", "")] for n in orphan_nics[:30]],
    )
    if orphan_nics:
        report.finding("low", f"{len(orphan_nics)} orphaned NIC(s). Free, but they clutter and confuse.")

    # Idle public IPs -- these DO cost money on Standard SKU
    public_ips = az("network", "public-ip", "list", default=[]) or []
    idle_ips = [ip for ip in public_ips if not (ip.get("ipConfiguration") or ip.get("natGateway"))]
    report.h(3, "Public IPs not attached to anything")
    report.table(
        ["Name", "SKU", "Resource group"],
        [[ip["name"], (ip.get("sku") or {}).get("name", ""), ip.get("resourceGroup", "")] for ip in idle_ips[:30]],
    )
    if idle_ips:
        report.finding(
            "medium",
            f"{len(idle_ips)} unattached public IP(s). Standard SKU static IPs are billed "
            "whether attached or not.",
        )

    # Empty resource groups
    groups = az("group", "list", default=[]) or []
    resources = az("resource", "list", default=[]) or []
    used = {(r.get("resourceGroup") or "").lower() for r in resources}
    empty = [g["name"] for g in groups if g["name"].lower() not in used]
    report.h(3, "Empty resource groups")
    report.table(["Name"], [[name] for name in empty])
    if empty:
        report.finding("low", f"{len(empty)} empty resource group(s): {', '.join(empty[:8])}.")

    # Stopped-but-allocated VMs still bill for compute
    vms = az("vm", "list", "-d", default=[]) or []
    stopped_allocated = [v for v in vms if v.get("powerState") == "VM stopped"]
    if stopped_allocated:
        report.h(3, "VMs stopped but still allocated")
        report.table(
            ["Name", "Size", "Resource group"],
            [[v["name"], (v.get("hardwareProfile") or {}).get("vmSize", ""), v.get("resourceGroup", "")] for v in stopped_allocated],
        )
        report.finding(
            "high",
            f"{len(stopped_allocated)} VM(s) are 'stopped' but still allocated, so compute is "
            "still billed. Deallocate them instead (az vm deallocate).",
        )


def section_terraform(report: Report, resources: list[dict]) -> None:
    report.h(2, "Terraform coverage")

    managed = [r for r in resources if (r.get("tags") or {}).get("managedBy", "").lower() == "terraform"]
    total = len(resources) or 1
    report.p(
        f"**{len(managed)}** of {len(resources)} resources carry `managedBy=terraform` "
        f"({100 * len(managed) // total}%).\n"
    )
    report.p(
        "That tag is a proxy, not proof -- resources created by other Terraform that does "
        "not set it will be undercounted. Compare against `terraform state list` for a "
        "real answer.\n"
    )

    if len(managed) < total * 0.5:
        report.finding(
            "medium",
            f"At most {100 * len(managed) // total}% of resources look Terraform-managed. "
            "Anything else is click-ops and will be silently reverted or duplicated by a "
            "future apply. Use /az-import to bring things under management.",
        )

    # Find likely Terraform state accounts.
    storage = az("storage", "account", "list", default=[]) or []
    candidates = [
        s for s in storage
        if "tfstate" in s["name"].lower()
        or "terraform" in s["name"].lower()
        or (s.get("tags") or {}).get("purpose", "").lower() == "terraform-state"
    ]
    report.h(3, "Likely Terraform state accounts")
    report.table(
        ["Name", "Resource group", "Replication", "Shared keys", "Versioning"],
        [
            [
                s["name"],
                s.get("resourceGroup", ""),
                (s.get("sku") or {}).get("name", ""),
                "enabled" if s.get("allowSharedKeyAccess") is not False else "disabled",
                "unknown",
            ]
            for s in candidates
        ],
    )
    if not candidates:
        report.finding(
            "low",
            "No obvious Terraform state storage account found. Either state lives elsewhere "
            "(Terraform Cloud, another subscription) or there is none yet -- "
            "bootstrap/scripts/bootstrap-backend.sh creates one.",
        )

    # Resource types this repo has modules for.
    repo_modules = {
        "microsoft.network/virtualnetworks": "virtual-network",
        "microsoft.network/networksecuritygroups": "virtual-network",
        "microsoft.network/routetables": "route-table",
        "microsoft.network/natgateways": "nat-gateway",
        "microsoft.network/bastionhosts": "bastion",
        "microsoft.network/applicationgateways": "application-gateway",
        "microsoft.network/privateendpoints": "private-endpoint",
        "microsoft.network/privatednszones": "private-dns-zone",
        "microsoft.keyvault/vaults": "key-vault",
        "microsoft.storage/storageaccounts": "storage-account",
        "microsoft.operationalinsights/workspaces": "log-analytics",
        "microsoft.compute/virtualmachines": "linux-vm / windows-vm",
        "microsoft.compute/virtualmachinescalesets": "vm-scale-set",
        "microsoft.containerservice/managedclusters": "aks",
        "microsoft.containerregistry/registries": "container-registry",
        "microsoft.web/sites": "app-service / function-app",
        "microsoft.web/serverfarms": "app-service / function-app",
        "microsoft.app/managedenvironments": "container-apps",
        "microsoft.dbforpostgresql/flexibleservers": "postgresql-flexible",
        "microsoft.documentdb/databaseaccounts": "cosmosdb",
        "microsoft.eventhub/namespaces": "eventhub",
        "microsoft.servicebus/namespaces": "service-bus",
        "microsoft.cache/redis": "redis",
        "microsoft.cognitiveservices/accounts": "ai-services",
        "microsoft.search/searchservices": "ai-search",
        "microsoft.machinelearningservices/workspaces": "ai-foundry",
        "microsoft.managedidentity/userassignedidentities": "user-assigned-identity",
    }

    by_type = collections.Counter((r.get("type") or "").lower() for r in resources)
    covered, uncovered = [], []
    for rtype, count in by_type.most_common():
        module = repo_modules.get(rtype)
        if module:
            covered.append([rtype.split("/")[-1], count, module])
        else:
            uncovered.append([rtype, count])

    report.h(3, "Resource types this repo already has a module for")
    report.table(["Type", "Count in subscription", "Module"], covered)

    report.h(3, "Resource types with no module here")
    report.table(["Type", "Count"], uncovered[:25])
    if uncovered:
        report.finding(
            "low",
            f"{len(uncovered)} resource type(s) in this subscription have no module in the "
            "library. Use /az-module <service> to add the ones you need.",
        )


# ---------------------------------------------------------------------------


def discover(subscription: dict, sections: list[str]) -> str:
    report = Report()
    sub_id = subscription["id"]

    report.h(1, f"Azure discovery: {subscription['name']}")
    report.p(f"- Subscription ID: `{sub_id}`")
    report.p(f"- Tenant: `{subscription.get('tenantId', '')}`")
    report.p(f"- State: {subscription.get('state', '')}")
    report.p("")
    report.p("_Read-only report. Every call was a GET; nothing was changed._")

    data: dict = {}
    if "inventory" in sections:
        data = section_inventory(report)

    resources = data.get("resources")
    if resources is None:
        resources = az("resource", "list", default=[]) or []

    if "exposure" in sections:
        section_exposure(report)
    if "identity" in sections:
        section_identity(report, sub_id)
    if "governance" in sections:
        section_governance(report, resources)
    if "waste" in sections:
        section_waste(report)
    if "terraform" in sections:
        section_terraform(report, resources)

    report.h(2, "Next steps")
    report.bullet("Address the high-severity items above first; they are exposure, not style.")
    report.bullet("`/az-import` brings existing resources under Terraform without recreating them.")
    report.bullet("`docs/private-endpoints.md` covers locking data services to the VNet.")
    report.bullet("`bootstrap/scripts/bootstrap-backend.sh` creates a state backend if there is none.")

    return report.render()


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Inventory an Azure subscription and report what to look at.",
    )
    parser.add_argument("--subscription", help="Subscription ID. Defaults to the current one.")
    parser.add_argument("--all-subscriptions", action="store_true", help="Report on every enabled subscription.")
    parser.add_argument("--output", help="Write markdown to this file instead of stdout.")
    parser.add_argument(
        "--section",
        action="append",
        choices=SECTIONS,
        help="Limit to one or more sections. Repeatable. Default: all.",
    )
    args = parser.parse_args()

    if shutil.which("az") is None:
        sys.exit("Azure CLI (az) not found on PATH.")

    current = az("account", "show")
    if not current:
        sys.exit("Not signed in to Azure. Run: az login")

    sections = args.section or SECTIONS

    if args.all_subscriptions:
        subs = az("account", "list", default=[]) or []
        subs = [s for s in subs if s.get("state") == "Enabled"]
    elif args.subscription:
        subprocess.run(["az", "account", "set", "--subscription", args.subscription], check=True)
        subs = [az("account", "show")]
    else:
        subs = [current]

    reports = []
    for sub in subs:
        if len(subs) > 1:
            print(f"Scanning {sub['name']} ({sub['id']}) ...", file=sys.stderr)
            subprocess.run(["az", "account", "set", "--subscription", sub["id"]], check=True)
        reports.append(discover(sub, sections))

    output = "\n\n---\n\n".join(reports)

    if args.output:
        with open(args.output, "w", encoding="utf-8") as handle:
            handle.write(output)
        print(f"Report written to {args.output}", file=sys.stderr)
    else:
        print(output)

    return 0


if __name__ == "__main__":
    sys.exit(main())
