# Cheat sheet

Everything you need without asking anyone. Keep this open on a second monitor.

New to this? Work through [LEARN.md](LEARN.md) first — lessons 1–6 run offline.

---

## The six commands

```powershell
./scripts/tf.ps1 -Env dev -Action init      # once per env, or after changing modules
./scripts/tf.ps1 -Env dev -Action plan      # ALWAYS before apply. Saves the plan.
./scripts/tf.ps1 -Env dev -Action apply     # applies the saved plan, nothing else
./scripts/tf.ps1 -Env dev -Action output    # endpoints, names, connection info
./scripts/tf.ps1 -Env dev -Action destroy   # dev only. Refuses on prod/uat/preprod.
terraform fmt -recursive .                  # before every commit
```

Bash: `./scripts/tf.sh dev plan`

The wrapper refuses to run if your `az` subscription doesn't match the environment's
tfvars. That check has saved people from applying dev config into prod.

---

## Turn something on

Edit `envs/<env>/terraform.tfvars`, then plan. That's the whole workflow.

```hcl
aks_enabled  = true          # Kubernetes + registry
ai_enabled   = true          # OpenAI models + AI Search
apps_enabled = true          # App Service / Container Apps / Functions
data_enabled = true          # Postgres / Cosmos / Redis / Service Bus / Event Hubs
vms_enabled  = true          # Linux + Windows VMs
bastion_enabled = true       # reach VMs without public IPs
grafana_enabled = true       # dashboards
```

Each has a settings object next to it. Examples:

```hcl
data = {
  redis_enabled       = true
  postgresql_enabled  = true
  postgresql_sku_name = "GP_Standard_D2ds_v5"
  postgresql_databases = { appdb = {} }
}

apps = {
  app_service_enabled  = true
  container_apps_enabled = true
  function_app_enabled = true
}
```

Full field list: `docs/CATALOG.md`, or the module's own README.

---

## Add an environment

```powershell
./scripts/new-environment.ps1 -Name qa      -AddressSpace 10.40.0.0/16
./scripts/new-environment.ps1 -Name staging -AddressSpace 10.50.0.0/16
./scripts/new-environment.ps1 -Name uat     -From prod -AddressSpace 10.60.0.0/16
```

Clone UAT and preprod **from prod**, not dev — you want prod's protective settings.
Address spaces must never overlap.

---

## Errors you will actually hit

| Error | Fix |
|---|---|
| `An argument named "x" is not expected here` | `python scripts/azurerm-schema.py type <resource> <arg>` — it's probably a typed attribute, not a block |
| `Error acquiring the state lock` | Confirm nothing else is running, then `-Action unlock -LockId <id from the error>` |
| `AuthorizationFailed` on a role assignment | The pipeline identity needs **Role Based Access Control Administrator**, not just Contributor |
| `PrincipalNotFound` | New service principal hasn't replicated. Set `principal_type = "ServicePrincipal"` and re-run |
| Key Vault `403` right after granting access | RBAC propagation lag. Wait 30s, re-apply. Second apply works. |
| `InsufficientQuota` deploying a model | Lower `capacity`, or pick another region. Quota is per region per subscription. |
| `VaultAlreadyExists` after a destroy | Soft delete holds the name. `az keyvault recover --name <name>` |
| `HA is not supported for this SKU` | Burstable (`B_`) Postgres can't do HA. Use `GP_`. |
| Private endpoint made, traffic still public | Missing DNS zone group. `nslookup` must return a 10.x address. See `docs/private-endpoints.md` |
| Plan always wants to change AKS node count | Normal — autoscaler owns it. `ignore_changes` handles it. Don't "fix" it. |
| AKS `Changing property 'x' is not allowed` | Needs `temporary_name_for_rotation`. The module defaults it. |
| App Gateway backend Unhealthy, app is fine | Wrong Host header. `pick_host_name_from_backend = true` |

Longer version: `docs/troubleshooting.md`

---

## Before you touch anything you didn't build

```bash
terraform plan -refresh-only    # did someone change Azure by hand?
terraform plan                  # is the code ahead of what's deployed?
```

| refresh-only | plan | Meaning |
|---|---|---|
| clean | clean | Healthy |
| clean | changes | Merged, never deployed |
| **drift** | clean | **Manual change. Your apply will revert it.** |
| drift | changes | Both. Stop and untangle. |

---

## Never do these

- **`terraform apply` without reading the plan.** Especially the `destroy` and
  `replace` lines.
- **`terraform state rm` / `force-unlock` while an apply might be running.** Corrupts state.
- **Edit a resource in the portal** that Terraform manages. Next apply reverts it.
- **`-target`** except in an emergency. It leaves state and config out of step.
- **Change a Cosmos partition key, or Postgres public↔private.** Permanent at creation.
- **Commit a `.tfvars` with real secrets.** Use Key Vault references.

---

## Permanent at creation — get these right first

VNet address space · Postgres private vs public · Cosmos partition key · Cosmos free
tier · AI Search SKU · Key Vault purge protection · storage hierarchical namespace ·
ACR / Event Hubs zone redundancy. Storage and Postgres disks grow but never shrink.

---

## Looking something up

```bash
python scripts/azurerm-schema.py attrs azurerm_kubernetes_cluster --depth 1
python scripts/azurerm-schema.py type azurerm_container_registry network_rule_set
python scripts/azurerm-schema.py deprecated 'cognitive|ai_'
```

Use this instead of guessing or googling — it reads the provider you're actually
pinned to.

---

## Where things are

| | |
|---|---|
| Find a service or task | `docs/CATALOG.md` |
| Step-by-step for a situation | `docs/COOKBOOK.md` |
| An error message | `docs/troubleshooting.md` |
| Taking over someone's estate | `docs/INHERITING.md` |
| Private endpoint DNS zones | `docs/private-endpoints.md` |
| What a module accepts | `modules/<name>/README.md` |

---

## If you're stuck and I'm not around

1. `terraform plan` and read it properly — the answer is usually in there
2. Search the error in `docs/troubleshooting.md`
3. `python scripts/azurerm-schema.py` if it's an argument problem
4. `git log -p envs/<env>/terraform.tfvars` — what changed recently?
5. `terraform show` — what does Terraform think exists?

Nothing in this repo applies anything without you running `apply`. You can always
plan, read, and walk away.
