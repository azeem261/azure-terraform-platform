---
name: az-discover
description: Inventory an Azure subscription you did not build and report what needs attention - exposure, privileged identities, untagged resources, waste, and Terraform coverage. Use on day one of an unfamiliar estate, or to audit an existing one. Read-only.
---

# Discover an Azure estate

Use this when you have access to a subscription but did not build it, or to audit one
you did. Entirely read-only: every call is a GET.

## Run it

```bash
python scripts/discover-azure.py --output discovery.md
```

Options worth knowing:

```bash
python scripts/discover-azure.py --section exposure --section identity   # narrow
python scripts/discover-azure.py --all-subscriptions --output estate.md  # whole tenant
python scripts/discover-azure.py --subscription <id>
```

Requires `az login`. If the user is not signed in, say so rather than guessing.

## Sections it produces

| Section | Answers |
|---|---|
| `inventory` | What exists, in which regions and resource groups |
| `exposure` | Public IPs, NSG rules open to the internet, publicly reachable data services, AKS API servers |
| `identity` | Who holds Owner/Contributor at subscription scope, orphaned assignments |
| `governance` | Tag coverage, naming drift, policy assignments, management locks |
| `waste` | Unattached disks and IPs, empty resource groups, VMs stopped but still allocated |
| `terraform` | How much looks Terraform-managed, where state accounts live, which resource types this repo already has modules for |

## Reporting to the user

The report opens with a severity-ranked "what to look at first" list. **Lead with that**,
not the inventory tables.

Then:

1. **Walk the high-severity findings.** These are exposure, not style: RDP or SSH open
   to the internet, a public AKS API server with no authorized IPs, anonymous blob
   access, a service principal holding Owner, VMs billing while "stopped".
   For each, say what it means and the concrete fix (which module or doc).
2. **Say how much is under Terraform.** The `managedBy=terraform` tag is a proxy, not
   proof — state the caveat. If coverage is low, everything else is click-ops and will
   be reverted or duplicated by a future apply.
3. **Point at the resource types with no module here**, and offer `/az-module` for the
   ones that matter.
4. **Do not paste the whole report.** Summarise, and tell them the file path.

## Follow-on actions

- Bring things under management: `/az-import`
- Lock data services to the VNet: `docs/private-endpoints.md`, recipe 8 in the cookbook
- No state backend found: `bootstrap/scripts/bootstrap-backend.sh`
