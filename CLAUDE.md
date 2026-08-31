# azureTerraform

Reusable Terraform library for Azure: modules, composable stacks, per-environment
roots, and Azure DevOps pipelines.

## Layout

```
modules/     single-purpose building blocks (one Azure service each), 30 of them
stacks/      compositions of modules that solve a whole problem
envs/        one root module + one state file per environment
pipelines/   Azure DevOps YAML (validate -> plan -> gated apply)
.github/     GitHub Actions equivalent
bootstrap/   one-time setup scripts (state backend, pipeline identity)
scripts/     tf wrapper, schema query, discovery, import, doc generator
examples/    standalone runnable examples proving modules work in isolation
docs/        CATALOG (index), COOKBOOK (recipes), troubleshooting, private endpoints
```

`docs/CATALOG.md` is the index — send the user there when they are looking for
something. `docs/COOKBOOK.md` has step-by-step recipes for common situations.

Dependency direction is strictly one way: `envs/` -> `stacks/` -> `modules/`.
A module never references a stack, and never reaches outside itself for data.

## The single most important workflow rule

**Never write azurerm HCL from memory. Query the provider schema first.**

The azurerm provider renames arguments across versions, converts nested blocks into
typed attributes, and deprecates whole resources. Guessing costs a validate cycle
per mistake; asking takes a second:

```bash
python scripts/azurerm-schema.py attrs azurerm_kubernetes_cluster --depth 1
python scripts/azurerm-schema.py grep azurerm_storage_account 'tls|public|shared'
python scripts/azurerm-schema.py type azurerm_container_registry network_rule_set
python scripts/azurerm-schema.py deprecated 'cognitive|ai_'
```

`type` is the one to reach for when a `dynamic` block fails with **"Unsupported
argument"**. In azurerm 4.x several things that look like blocks are typed
list-of-object attributes and must be *assigned*, not declared:

```hcl
# WRONG - network_rule_set is an attribute, not a block
dynamic "network_rule_set" {
  for_each = local.enabled ? [1] : []
  content { default_action = "Deny" }
}

# RIGHT
network_rule_set = local.enabled ? [{
  default_action = "Deny"
  ip_rule        = [for cidr in var.allowed_ip_rules : { action = "Allow", ip_range = cidr }]
}] : []
```

Refresh the cache after changing a provider pin: `python scripts/azurerm-schema.py refresh`.

## Verifying changes

Every module, stack and env must pass these before you call the work done:

```bash
terraform fmt -recursive .

# validate everything (no Azure credentials needed)
for d in modules/*/ stacks/*/ envs/*/; do
  terraform -chdir="$d" init -backend=false >/dev/null && terraform -chdir="$d" validate
done
```

`init -backend=false` is what makes this work unauthenticated. `validate` checks
attribute names against the real provider schema, so it catches the mistakes that
matter most here.

Module and stack READMEs are generated from the HCL. After changing any variable or
output description, regenerate them:

```bash
python scripts/gen-module-docs.py
python scripts/gen-module-docs.py --check   # CI: fails when stale
```

Use `/az-verify` to run the whole sweep.

## Module conventions

Every module has exactly four files:

| File | Contents |
|---|---|
| `versions.tf` | `required_version` and `required_providers`. Only providers actually used. |
| `variables.tf` | Inputs, every one with a `description`. |
| `main.tf` | Resources, opening with a comment explaining the module's opinions. |
| `outputs.tf` | Outputs, every one with a `description`. |

Rules that hold throughout:

- **Standard inputs**, in this order: `name`, `resource_group_name`, `location`, `tags`.
- **Descriptions explain trade-offs, not types.** `"Storage replication type"` is
  worthless; `"LRS for dev, ZRS or GZRS for prod"` is not. Where a setting is
  irreversible, permanent, or a common failure, say so in the description.
- **`log_analytics_workspace_id`** is an optional input on anything that emits
  diagnostics; `null` skips the diagnostic setting.
- **Secure defaults**, with any relaxation documented. TLS 1.2 floors, no anonymous
  access, no public IPs on VMs, identities on by default.
- **`resource "..." "this"`** is the name for a module's single primary resource.
- **Optional resources** use `count = var.x_enabled ? 1 : 0`, and outputs read them
  with `try(resource.this[0].attr, null)` so a disabled feature yields `null` rather
  than an error.
- **Sensitive outputs** are marked `sensitive = true`.
- **`sensitive` variables cannot drive `for_each` or `count`.** Iterate the key set
  instead and look values up by key:
  ```hcl
  for_each = toset(nonsensitive(keys(var.secrets)))
  value    = var.secrets[each.key].value  # still sensitive
  ```
- **`lifecycle { ignore_changes = [...] }}` where another system owns a value** —
  autoscaled node counts, VM passwords rotated out of band, Azure-chosen zones.
  Without it, every plan shows spurious drift and fights the other system.

## Stack conventions

Stacks take one `foundation` object rather than a dozen loose inputs:

```hcl
variable "foundation" {
  type = object({
    resource_group_name        = string
    location                   = string
    tags                       = map(string)
    names                      = map(string)
    subnet_ids                 = map(string)
    log_analytics_workspace_id = optional(string)
    key_vault_id               = optional(string)
  })
}
```

`platform-foundation` produces it; `envs/<env>/main.tf` assembles it once into
`local.foundation` and hands it to every add-on. Names, tags and subnet IDs are
therefore derived in exactly one place.

Available stacks:

| Stack | Creates |
|---|---|
| `platform-foundation` | naming, RG, Log Analytics, Key Vault, VNet + subnets, storage, private DNS, Bastion |
| `aks-platform` | ACR, AKS, workload identities federated to K8s service accounts |
| `ai-platform` | AI Services + model deployments, AI Search, optional AI Foundry hub/projects |
| `app-platform` | App Service, Container Apps, Application Gateway + WAF |
| `data-platform` | PostgreSQL, Cosmos DB, Event Hubs, private endpoints |
| `vm-workload` | Linux VMs, Windows VMs, scale sets |

## Naming and tagging

Never hand-write a resource name. The `naming` module emits every name from one
convention: `<abbrev>-<workload>-<env>-<region>-<instance>`, compacted for resources
that forbid dashes.

```hcl
name = var.foundation.names["kubernetes_cluster"]   # aks-payments-dev-weu-001
name = var.foundation.names["storage_account"]      # stpaymentsdevweu001
```

Adding a resource type means adding one entry to `dashed_abbrev` (or
`compact_abbrev`) in `modules/naming/main.tf`. The module creates nothing, so you can
apply it standalone to check output:

```bash
terraform -chdir=modules/naming apply
```

## Environments

`envs/dev`, `envs/test` and `envs/prod` share identical `main.tf`, `variables.tf`,
`variables-addons.tf` and `outputs.tf`. **Only `terraform.tfvars`, `backend.hcl` and
the prod provider `features` block differ.**

When you change one env root's structure, apply the same change to all three. If a
change belongs in only one environment, it belongs in that environment's `.tfvars`,
not its `main.tf`.

Each add-on is off by default and turned on from tfvars:

```hcl
aks_enabled = true
aks = {
  sku_tier          = "Standard"
  default_node_pool = { vm_size = "Standard_D4s_v5", min_count = 3, max_count = 8 }
}
```

Prod deliberately resists destruction: purge protection, a resource group
`CanNotDelete` lock, and `purge_soft_delete_on_destroy = false`. Do not "fix" a
failing prod destroy by removing these.

## Running Terraform

Use the wrapper. It supplies `-backend-config` and `-var-file`, refuses to run when
your `az` subscription does not match the environment's tfvars, and demands
confirmation outside dev.

```powershell
./scripts/tf.ps1 -Env dev -Action init
./scripts/tf.ps1 -Env dev -Action plan
./scripts/tf.ps1 -Env dev -Action apply
```

```bash
./scripts/tf.sh dev plan          # Linux / WSL equivalent
```

`plan` writes `tfplan`; `apply` then applies that saved plan, so what runs is what
was reviewed.

## Azure gotchas worth remembering

These are all encoded in the modules, but they explain why things look the way they do.

- **Subnet names Azure dictates.** `AzureBastionSubnet` (/26 minimum) and
  `GatewaySubnet`. Any other name fails with an unhelpful error.
- **Private endpoints need a DNS zone group**, or the service FQDN keeps resolving to
  its public IP and traffic silently leaves the VNet. Zone names must match Microsoft's
  exactly — use `well_known_zones` from `modules/private-dns-zone`, never type them.
- **Closing a data-plane firewall locks Terraform out too.** Storage containers,
  queues, tables and shares are data-plane operations. `network_rules.default_action = "Deny"`
  from a build agent whose egress IP is not allow-listed fails at *apply*, not plan.
- **Key Vault RBAC propagation is eventually consistent.** Writing secrets in the same
  apply that grants the role needs a delay; `modules/key-vault` uses `time_sleep` for this.
- **AKS `temporary_name_for_rotation`** is mandatory for in-place node pool changes
  (VM size, OS disk, subnet). Defaulted in the module.
- **AKS ACR access belongs to the *kubelet* identity**, not the cluster identity. That
  is what `az aks update --attach-acr` does; the module does it in Terraform instead.
- **Workload identity subjects are matched exactly**:
  `system:serviceaccount:<namespace>:<serviceaccount>`. A typo fails with an opaque
  token-exchange error.
- **Irreversible at creation**: PostgreSQL private vs public access, Cosmos free tier,
  Cosmos Periodic -> Continuous backup, AI Search SKU, ACR/Event Hubs zone redundancy,
  storage hierarchical namespace, Key Vault purge protection. Storage and Postgres
  disks grow but never shrink.
- **Burstable (`B_`) PostgreSQL SKUs cannot use high availability.**
- **Cosmos partition counts** must be 1, 2, 3, 4, 6, or 12 for AI Search partitions;
  Cosmos partition keys are permanent.
- **Application Gateway needs a dedicated subnet** and its config is six correlated
  collections whose names must match. `modules/application-gateway` derives them all
  from one `sites` map for that reason.
- **Start WAF in `Detection` mode.** Going straight to `Prevention` reliably blocks
  legitimate traffic.
- **Model deployment capacity is quota-bound** per region per subscription, and model
  availability varies by region. A clean plan can still fail at apply.

## Other tooling

| Script | For |
|---|---|
| `scripts/discover-azure.py` | Audit an estate you did not build. Read-only; ranks findings by severity. |
| `scripts/import-existing.py` | Generate `import` blocks to adopt existing resources. |
| `scripts/gen-module-docs.py` | Regenerate module and stack READMEs from HCL. |
| `scripts/azurerm-schema.py` | Query the provider schema (see above). |

All are Python so they work on Windows and Linux alike. The shell wrappers
(`scripts/tf.*`, `bootstrap/scripts/*`) exist in both PowerShell and bash form; keep
them in step when changing either.

## Adding things

**A new module** — `/az-module <service-name>`, or by hand:
1. `python scripts/azurerm-schema.py attrs azurerm_<resource>` first.
2. Create the four files following the conventions above.
3. Add a naming abbreviation to `modules/naming/main.tf` if the type is new.
4. `terraform fmt` then `init -backend=false` then `validate`.

**A new service in an existing stack** — add the module call gated on a new
`*_enabled` variable, add its outputs, then mirror the variable into
`envs/*/variables-addons.tf` and wire it in all three `envs/*/main.tf`.

**A whole new stack** — `/az-stack <name>`. Take one `foundation` object, expose
`*_enabled` toggles, and wire it into all three env roots.

## Constraints

- Terraform `>= 1.9` (uses `optional()` with defaults in object types).
- azurerm `>= 4.0, < 5.0`. Pinned per module in `versions.tf`; keep them consistent.
- Windows dev machine: PowerShell scripts are primary, `.sh` equivalents provided for
  Linux build agents.
- No Terraform Cloud. State lives in Azure Storage with Entra ID auth
  (`use_azuread_auth = true`), no storage keys anywhere.
