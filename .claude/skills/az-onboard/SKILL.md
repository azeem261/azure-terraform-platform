---
name: az-onboard
description: Adapt this Terraform repo to a new Azure project or subscription - state backend, pipeline identity, subscription IDs, workload name, and Azure DevOps setup. Use on day one of a new engagement, or when pointing the repo at a different subscription or tenant.
---

# Onboard this repo onto a project

Walk through setup in order. Each step depends on the previous one, so do not skip
ahead. Confirm with the user before anything that creates Azure resources.

## 1. Gather what you need

Ask for whatever you cannot discover:

- Subscription IDs per environment (they may all be one subscription)
- Workload name — 2-12 lowercase alphanumeric characters, appears in every resource name
- Primary Azure region
- Azure DevOps organisation and project name
- Platform team Entra ID group object ID (for Key Vault and AKS admin access)

Discover the rest:

```bash
az account list --query "[].{name:name, id:id, tenant:tenantId, default:isDefault}" -o table
az account show --query "{sub:name, id:id, tenant:tenantId, user:user.name}" -o json
```

## 2. Create the state backend

This cannot be managed by the Terraform it stores state for, so it is a script:

```powershell
./bootstrap/scripts/bootstrap-backend.ps1 -Location <region>
```

It creates a locked resource group, a ZRS storage account with versioning, soft
delete and **shared key access disabled**, the containers, and the RBAC grant. Then it
fills the storage account name into every `envs/*/backend.hcl` for you.

Verify no placeholders survive:

```bash
grep -rn REPLACE_WITH_STATE_ACCOUNT envs/ || echo "all backends configured"
```

## 3. Set the workload and subscriptions

Edit each `envs/<env>/terraform.tfvars`:

- `subscription_id` — the real ID, replacing the zeros placeholder
- `workload` — the workload name
- `location`
- `address_space` — **non-overlapping per environment**, and non-overlapping with
  anything the estate already peers to. Defaults are 10.10/10.20/10.30. The subnet
  layout derives from this automatically.
- `owner`, `cost_center`
- `key_vault_admin_principal_ids` — the platform team group

Also update the `key` in each `backend.hcl` to `<workload>/<env>.tfstate`.

Check nothing is left:

```bash
grep -rn "00000000-0000-0000-0000-000000000000" envs/ || echo "all subscriptions set"
```

## 4. Create the pipeline identity

Preferred (no secrets to rotate):

1. In Azure DevOps: **Project Settings -> Service connections -> New -> Azure Resource
   Manager -> Workload identity federation (manual)**. It shows an Issuer URL and a
   Subject Identifier.
2. Run:

   ```powershell
   ./bootstrap/scripts/new-pipeline-identity.ps1 -AuthMode Oidc `
       -DisplayName sp-terraform-<workload> `
       -Issuer '<issuer from ADO>' `
       -Subject '<subject from ADO>'
   ```

3. Paste the printed Client ID and Tenant ID back into the ADO dialog and save.

Repeat per environment if you are using separate service connections (recommended).

Where federation is unavailable, use `-AuthMode Secret` and set `authMode: spn` in the
pipeline. Store the secret in Key Vault linked to an ADO variable group, not as a
plain pipeline variable.

The identity gets **Contributor + Role Based Access Control Administrator**, not Owner.
RBAC Administrator is required because this configuration creates role assignments;
Owner is avoided because it lets the pipeline grant Owner.

## 5. Wire up Azure DevOps

1. Create Environments named `dev`, `test`, `prod` (**Pipelines -> Environments**).
2. Add an **Approvals** check to `test` and `prod`. This is the real gate — a YAML
   condition can be edited in the same PR as the change it guards.
3. Create the pipeline from `pipelines/azure-pipelines.yml`.
4. Update the service connection names in that file's `variables` block to match what
   you created.

## 6. First apply

Smallest possible first step — foundation only, dev only, everything else off:

```powershell
./scripts/tf.ps1 -Env dev -Action init
./scripts/tf.ps1 -Env dev -Action plan
```

Read the plan with the user. It should create a resource group, Log Analytics, Key
Vault, VNet with seven subnets and their NSGs, and a storage account. Then apply, then
turn on add-ons one at a time.

## 7. Refresh the schema cache

```bash
python scripts/azurerm-schema.py refresh
```

## Report

Summarise what was created, what still needs a human (ADO approvals, group object
IDs), and the exact next command to run.
