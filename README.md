# azureTerraform

A portable Terraform library for Azure. Bring it to a project, point it at a
subscription, and turn on the pieces you need.

**Never used this before? → [LEARN.md](LEARN.md)** — eight hands-on lessons. The first
six need no Azure account, no internet and no credentials, so you can do them now.

**Need something mid-task? → [CHEATSHEET.md](CHEATSHEET.md)** — the six commands, the
errors you will hit, and where everything lives. One page.

Everything here validates against **azurerm 4.81** on **Terraform 1.15**.

```
modules/     31 single-purpose modules, one Azure service each
stacks/      6 compositions that solve a whole problem
envs/        dev / test / prod roots, one state file each
pipelines/   Azure DevOps: validate -> plan -> gated apply, plus drift detection
.github/     GitHub Actions equivalent
bootstrap/   one-time setup (state backend, pipeline identity)
scripts/     tf wrapper, schema query, estate discovery, import, doc generator
examples/    standalone runnable examples
docs/        catalog, cookbook, private endpoint lookup, troubleshooting
.claude/     CLAUDE.md conventions + eight slash commands
```

**Lost? Start at [docs/CATALOG.md](docs/CATALOG.md)** — one page mapping every service,
task, and error to the thing that handles it. For step-by-step situations, see
[docs/COOKBOOK.md](docs/COOKBOOK.md).

Every script has a PowerShell and a bash form, or is Python (which is both).

## Getting started on a new project

```powershell
# 1. Create the state backend (once per subscription). Fills in every backend.hcl.
./bootstrap/scripts/bootstrap-backend.ps1 -Location westeurope

# 2. Edit envs/dev/terraform.tfvars: subscription_id, workload, address_space.

# 3. Plan and apply the foundation.
./scripts/tf.ps1 -Env dev -Action init
./scripts/tf.ps1 -Env dev -Action plan
./scripts/tf.ps1 -Env dev -Action apply
```

Or let Claude Code walk you through it: **`/az-onboard`**.

That first apply gives you a resource group, Log Analytics + App Insights, a Key
Vault, a VNet with seven purpose-built subnets and per-subnet NSGs, and a storage
account. Everything else is off until you ask for it.

## Turning things on

Each capability is one flag in `terraform.tfvars`:

```hcl
aks_enabled = true
aks = {
  sku_tier = "Standard"
  default_node_pool     = { vm_size = "Standard_D4s_v5", min_count = 3, max_count = 8 }
  additional_node_pools = { apps = { vm_size = "Standard_D8s_v5", max_count = 12 } }

  # Pods get Azure access with no stored secrets.
  workload_identities = {
    api = {
      namespace       = "payments"
      service_account = "api"
      role_assignments = {
        vault = { scope = "<key-vault-id>", role_definition_name = "Key Vault Secrets User" }
      }
    }
  }
}

ai_enabled = true
ai = {
  model_deployments = {
    "gpt-4o-mini"            = { model_name = "gpt-4o-mini", capacity = 30 }
    "text-embedding-3-large" = { model_name = "text-embedding-3-large", capacity = 30 }
  }
  search_enabled      = true
  foundry_hub_enabled = true
  foundry_projects    = { research = {} }
}

data_enabled = true
data = {
  postgresql_enabled        = true
  postgresql_sku_name       = "GP_Standard_D2ds_v5"
  postgresql_databases      = { appdb = {} }
  private_endpoints_enabled = true
}
```

Then `./scripts/tf.ps1 -Env dev -Action plan`.

## What is in the box

**Stacks** — compose modules into something useful:

| Stack | What you get |
|---|---|
| `platform-foundation` | naming/tagging, RG, Log Analytics, Key Vault, VNet + subnets + NSGs, storage, private DNS, Bastion |
| `aks-platform` | ACR, AKS (Entra RBAC, CNI overlay, autoscale), workload identities federated to K8s service accounts, ACR attach |
| `ai-platform` | AI Services / Azure OpenAI + model deployments, AI Search, AI Foundry hub + projects, keyless RAG wiring |
| `app-platform` | App Service (+ staging slot), Container Apps, Application Gateway + WAF with auto-derived backends |
| `data-platform` | PostgreSQL Flexible, Cosmos DB, Event Hubs, private endpoints |
| `vm-workload` | Linux VMs, Windows VMs, scale sets with autoscale |

**Modules** — 31 of them:

`naming` · `resource-group` · `virtual-network` · `key-vault` · `log-analytics` ·
`storage-account` · `private-endpoint` · `private-dns-zone` · `role-assignment` ·
`user-assigned-identity` · `linux-vm` · `windows-vm` · `vm-scale-set` · `bastion` ·
`aks` · `container-registry` · `app-service` · `container-apps` ·
`application-gateway` · `ai-foundry` · `ai-services` · `ai-search` ·
`postgresql-flexible` · `cosmosdb` · `eventhub` · `managed-grafana` · `service-bus` · `redis` ·
`function-app` · `route-table` · `nat-gateway`

Each has a generated `README.md` listing every input, default and output, so a module
can be lifted into an unrelated repo on its own.

## Opinions this repo holds

These are deliberate, and the reasoning is in each module's header comment.

- **No hand-written resource names.** One convention module emits every name:
  `rg-payments-dev-weu-001`, `stpaymentsdevweu001`, respecting each service's rules.
- **No storage account keys.** State auth is Entra ID (`use_azuread_auth`), and the
  bootstrap script disables shared keys on the state account outright.
- **No secrets in pipelines**, when workload identity federation is available. Both
  auth modes ship; OIDC is the default.
- **No public IPs on VMs.** Bastion instead, with native-client tunnelling on.
- **Secretless pods.** AKS workload identity and the OIDC issuer are on by default.
- **Diagnostics everywhere.** Every module that can emit logs takes an optional
  workspace ID and wires up the diagnostic setting.
- **Prod resists destruction.** Purge protection, a resource group `CanNotDelete` lock,
  and `purge_soft_delete_on_destroy = false`.
- **Apply what was reviewed.** The pipeline applies a published plan artifact, never a
  fresh plan generated after approval.
- **Drift is surfaced, not discovered later.** A scheduled pipeline plans every
  environment and fails when Azure stops matching state.
- **Contributor + RBAC Administrator, never Owner** for the pipeline identity.

## Working on it

```bash
terraform fmt -recursive .

# Validate everything without Azure credentials
for d in modules/*/ stacks/*/ envs/*/; do
  terraform -chdir="$d" init -backend=false >/dev/null && terraform -chdir="$d" validate
done
```

**Never write azurerm HCL from memory.** Ask the provider:

```bash
python scripts/azurerm-schema.py attrs azurerm_kubernetes_cluster --depth 1
python scripts/azurerm-schema.py type azurerm_container_registry network_rule_set
python scripts/azurerm-schema.py deprecated 'cognitive|ai_'
```

Other tools:

```bash
python scripts/discover-azure.py --output discovery.md   # audit an estate you inherited
python scripts/import-existing.py --resource-group rg-x  # adopt existing resources
python scripts/gen-module-docs.py                        # regenerate module READMEs
python scripts/gen-module-docs.py --check                # CI: fail if docs are stale
```

That last command is how this repo found that `azurerm_ai_services` is deprecated in
favour of `azurerm_cognitive_account`, and that `enable_rbac_authorization` has been
superseded — before writing a line of the affected modules.

## Claude Code commands

| Command | Does |
|---|---|
| `/az-onboard` | Set the repo up on a new project or subscription |
| `/az-verify` | fmt, validate everything, check provider declarations and env drift |
| `/az-plan dev` | Plan an environment and explain the diff, flagging destructive changes |
| `/az-module <service>` | Scaffold a new module, schema-verified |
| `/az-stack <name>` | Create a new stack and wire it into all three envs |
| `/az-add-service <x>` | Thread an existing module through stack -> envs -> tfvars |
| `/az-discover` | Inventory an estate you did not build; rank what needs attention |
| `/az-import` | Adopt existing Azure resources without recreating them |

`CLAUDE.md` carries the conventions, and a list of the Azure traps encoded in these
modules — irreversible settings, exact-match strings, and the operations that fail at
apply rather than at plan.

## CI

Both are provided; the Terraform layout is identical either way.

- **Azure DevOps**: `pipelines/azure-pipelines.yml`, with OIDC *and* client-secret
  templates behind one `authMode` parameter.
- **GitHub Actions**: `.github/workflows/terraform.yml`, OIDC only, with the plan
  posted as a PR comment.

### Azure DevOps

1. Create service connections (workload identity federation preferred) and run
   `bootstrap/scripts/new-pipeline-identity.ps1` to grant them roles.
2. Create ADO Environments `dev`, `test`, `prod` and add **Approvals** to test and
   prod. That check is the real gate — a YAML condition can be edited in the same pull
   request as the change it is meant to guard.
3. Point a pipeline at `pipelines/azure-pipelines.yml` and update the service
   connection names in its `variables` block.

Pull requests get validate + a dev plan. Merges to `main` run dev, then test, then
prod, each gated, each applying its own reviewed plan artifact.

## Requirements

- Terraform >= 1.9 (uses `optional()` with defaults)
- azurerm >= 4.0, < 5.0
- Azure CLI, signed in
- Python 3 for `scripts/azurerm-schema.py`
- PowerShell for the bootstrap scripts (`.sh` equivalents provided for Linux agents)

## Docs

- [docs/CATALOG.md](docs/CATALOG.md) — one-page index: every service, task and error
  mapped to what handles it
- [docs/COOKBOOK.md](docs/COOKBOOK.md) — 15 recipes for real situations: new project,
  inherited estate, importing, private networking, forced egress, credential rotation,
  lost state
- [docs/private-endpoints.md](docs/private-endpoints.md) — subresource names and
  privatelink DNS zones for 35+ services, and how to tell when DNS is silently wrong
- [docs/troubleshooting.md](docs/troubleshooting.md) — the errors you will hit and what
  they actually mean
- [docs/INHERITING.md](docs/INHERITING.md) — taking over an estate someone else built,
  and what to extract from them before they leave
- [CLAUDE.md](CLAUDE.md) — conventions, module contract, Azure gotchas
