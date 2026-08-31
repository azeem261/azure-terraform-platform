# Catalog — find it fast

One page to answer "where is the thing for X". Start here rather than browsing
directories. For commands and errors, see [../CHEATSHEET.md](../CHEATSHEET.md).

- **Recipes** for multi-step situations: [COOKBOOK.md](COOKBOOK.md)
- **Errors** and what they mean: [troubleshooting.md](troubleshooting.md)
- **Private endpoint** subresources and DNS zones: [private-endpoints.md](private-endpoints.md)
- **Conventions** and Azure traps: [../CLAUDE.md](../CLAUDE.md)
- **Taking over somebody else's estate**: [INHERITING.md](INHERITING.md)

---

## I need to deploy an Azure service

| Service | Module | Reachable from tfvars via |
|---|---|---|
| Resource group | [`resource-group`](../modules/resource-group) | foundation (always) |
| Virtual network, subnets, NSGs | [`virtual-network`](../modules/virtual-network) | foundation (always) |
| Route table / forced tunnelling | [`route-table`](../modules/route-table) | `route_tables` |
| NAT gateway / stable egress IP | [`nat-gateway`](../modules/nat-gateway) | `nat_gateways` |
| Private endpoint | [`private-endpoint`](../modules/private-endpoint) | `data.private_endpoints_enabled` |
| Private DNS zones | [`private-dns-zone`](../modules/private-dns-zone) | `private_dns_zones` |
| Azure Bastion | [`bastion`](../modules/bastion) | `bastion_enabled` |
| Key Vault | [`key-vault`](../modules/key-vault) | foundation (always) |
| Log Analytics + App Insights | [`log-analytics`](../modules/log-analytics) | foundation (always) |
| Storage account | [`storage-account`](../modules/storage-account) | `storage_enabled` |
| Managed identity + federation | [`user-assigned-identity`](../modules/user-assigned-identity) | `aks.workload_identities` |
| Managed Grafana | [`managed-grafana`](../modules/managed-grafana) | `grafana_enabled` |
| Role assignments (bulk) | [`role-assignment`](../modules/role-assignment) | used inside stacks |
| Naming and tagging | [`naming`](../modules/naming) | foundation (always) |
| Linux VM | [`linux-vm`](../modules/linux-vm) | `vms.linux_vms` |
| Windows VM | [`windows-vm`](../modules/windows-vm) | `vms.windows_vms` |
| VM scale set + autoscale | [`vm-scale-set`](../modules/vm-scale-set) | `vms.scale_sets` |
| AKS | [`aks`](../modules/aks) | `aks_enabled` |
| Container registry | [`container-registry`](../modules/container-registry) | `aks.registry_enabled` |
| App Service (web app) | [`app-service`](../modules/app-service) | `apps.app_service_enabled` |
| Functions | [`function-app`](../modules/function-app) | `apps.function_app_enabled` |
| Container Apps | [`container-apps`](../modules/container-apps) | `apps.container_apps_enabled` |
| Application Gateway + WAF | [`application-gateway`](../modules/application-gateway) | `apps.application_gateway_enabled` |
| Azure OpenAI / AI Services | [`ai-services`](../modules/ai-services) | `ai_enabled` |
| AI Foundry hub + projects | [`ai-foundry`](../modules/ai-foundry) | `ai.foundry_hub_enabled` |
| AI Search | [`ai-search`](../modules/ai-search) | `ai.search_enabled` |
| PostgreSQL Flexible | [`postgresql-flexible`](../modules/postgresql-flexible) | `data.postgresql_enabled` |
| Cosmos DB | [`cosmosdb`](../modules/cosmosdb) | `data.cosmosdb_enabled` |
| Event Hubs | [`eventhub`](../modules/eventhub) | `data.eventhub_enabled` |
| Service Bus | [`service-bus`](../modules/service-bus) | `data.service_bus_enabled` |
| Redis | [`redis`](../modules/redis) | `data.redis_enabled` |

Every module is reachable from `terraform.tfvars`. Nothing requires editing HCL to
switch on.

## I need a whole platform, not one service

| I want | Stack |
|---|---|
| The shared base (network, vault, logging, naming) | [`platform-foundation`](../stacks/platform-foundation) |
| Kubernetes with a registry and secretless pods | [`aks-platform`](../stacks/aks-platform) |
| Models, retrieval, and a Foundry workbench | [`ai-platform`](../stacks/ai-platform) |
| Web apps, containers, a WAF in front | [`app-platform`](../stacks/app-platform) |
| Databases, queues, private endpoints | [`data-platform`](../stacks/data-platform) |
| Virtual machines and scale sets | [`vm-workload`](../stacks/vm-workload) |

## I need to do a thing

| Task | How |
|---|---|
| Set the repo up on a new project | `/az-onboard`, or [COOKBOOK: new project](COOKBOOK.md#1-start-on-a-brand-new-project) |
| Create the state backend | `bootstrap/scripts/bootstrap-backend.ps1` / `.sh` |
| Create a pipeline identity | `bootstrap/scripts/new-pipeline-identity.ps1` / `.sh` |
| Plan or apply an environment | `scripts/tf.ps1 -Env dev -Action plan` / `scripts/tf.sh dev plan` |
| Check everything still validates | `/az-verify` |
| Understand an estate I inherited | `/az-inherit`, [INHERITING.md](INHERITING.md) |
| Audit what exists in a subscription | `python scripts/discover-azure.py` |
| Add an environment (qa, staging, uat) | `scripts/new-environment.ps1 -Name qa -AddressSpace 10.40.0.0/16` |
| Move a workload from ACA to AKS | [COOKBOOK 15](COOKBOOK.md#15-move-a-workload-from-container-apps-to-aks) |
| Bring existing resources into Terraform | `python scripts/import-existing.py`, `/az-import` |
| Look up an azurerm argument | `python scripts/azurerm-schema.py attrs <resource>` |
| Find out if something is a block or attribute | `python scripts/azurerm-schema.py type <resource> <arg>` |
| Check for deprecated resources | `python scripts/azurerm-schema.py deprecated <pattern>` |
| Regenerate module READMEs | `python scripts/gen-module-docs.py` |
| Run module tests | `terraform -chdir=modules/naming test` |
| Catch changes made outside Terraform | `pipelines/drift-detection.yml` (scheduled) |
| Add a module for a new service | `/az-module <service>` |
| Add a new stack | `/az-stack <name>` |
| Expose an existing module in tfvars | `/az-add-service <module> into <stack>` |
| Unlock stuck state | `scripts/tf.ps1 -Env dev -Action unlock -LockId <id>` |

## I need to solve a problem

| Symptom | Look at |
|---|---|
| `An argument named "x" is not expected here` | [troubleshooting: provider and schema](troubleshooting.md#provider-and-schema) |
| `AuthorizationFailed` creating a role assignment | [troubleshooting: authentication](troubleshooting.md#authentication-and-permissions) |
| `PrincipalNotFound` | [troubleshooting: authentication](troubleshooting.md#authentication-and-permissions) |
| Key Vault 403 right after granting access | [troubleshooting: authentication](troubleshooting.md#authentication-and-permissions) |
| `AADSTS70021` on a pod's token exchange | [troubleshooting: authentication](troubleshooting.md#authentication-and-permissions) |
| Private endpoint made, traffic still public | [private-endpoints.md](private-endpoints.md) |
| Storage container creation 403 | [troubleshooting: storage and state](troubleshooting.md#storage-and-state) |
| `Error acquiring the state lock` | [troubleshooting: storage and state](troubleshooting.md#storage-and-state) |
| Plan always wants to change AKS node count | [troubleshooting: service-specific](troubleshooting.md#service-specific) |
| PostgreSQL `HA is not supported for this SKU` | [troubleshooting: service-specific](troubleshooting.md#service-specific) |
| `InsufficientQuota` deploying a model | [troubleshooting: service-specific](troubleshooting.md#service-specific) |
| Key Vault name still taken after destroy | [troubleshooting: service-specific](troubleshooting.md#service-specific) |
| App Gateway backend Unhealthy but app fine | [troubleshooting: networking](troubleshooting.md#networking) |

## Things that are permanent once created

Get these right before the first apply; changing them later means rebuilding.

| Setting | Where |
|---|---|
| VNet address space (practically) | `address_space` in tfvars |
| PostgreSQL private vs public access | `data.postgresql_private_access_enabled` |
| PostgreSQL/storage disk size (grows only) | `postgresql_storage_mb`, storage tier |
| Cosmos partition key | `data.cosmosdb_containers[*].partition_key_paths` |
| Cosmos free tier, Periodic → Continuous backup | `cosmosdb` module inputs |
| AI Search SKU | `ai.search_sku` |
| Key Vault purge protection (one-way on) | `key_vault_purge_protection_enabled` |
| Storage hierarchical namespace | `is_hns_enabled` |
| ACR / Event Hubs zone redundancy | module inputs |
| Redis scale-down (not supported) | `redis` capacity |
| Service Bus Premium partitions | `premium_messaging_partitions` |

## Where things live

```
CLAUDE.md                       conventions, module contract, Azure traps
README.md                       overview and quick start
docs/CATALOG.md                 this page
docs/COOKBOOK.md                step-by-step recipes
docs/troubleshooting.md         errors and fixes
docs/private-endpoints.md       subresource + DNS zone lookup
modules/<name>/README.md        generated inputs/outputs per module
stacks/<name>/README.md         generated, plus which modules it composes
envs/<env>/terraform.tfvars     the only file that differs between environments
pipelines/azure-pipelines.yml   Azure DevOps
.github/workflows/terraform.yml GitHub Actions
bootstrap/scripts/              one-time setup (state backend, identity)
scripts/                        tf wrapper, schema query, discovery, import, docs
examples/                       standalone runnable examples
.claude/skills/                 slash commands
```
