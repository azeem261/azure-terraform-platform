# ai-platform

AI platform: AI Services with model deployments, AI Search, and an optional
AI Foundry hub with projects.

Two layers here, and they serve different audiences:

ai_services_enabled  - the runtime. An AI Services (or Azure OpenAI) account plus
model deployments. This is what application code calls.
Enable this alone if you are just consuming models.

foundry_hub_enabled  - the workbench. An AI Foundry hub and projects for prompt
flow, evaluation and fine-tuning. Needs a Key Vault and
storage account, and takes noticeably longer to provision.

The cross-service grants at the bottom are what make retrieval-augmented generation
work without API keys: the AI Services identity can query the search index, and the
search identity can call embedding models to vectorise documents.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "ai_platform" {
  source = "./stacks/ai-platform"

  foundation = {}
}
```

## Modules used

- [`ai-foundry`](../../modules/ai-foundry)
- [`ai-search`](../../modules/ai-search)
- [`ai-services`](../../modules/ai-services)
- [`role-assignment`](../../modules/role-assignment)

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `foundation` | `object({ resource_group_name = string...` | Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `ai_developer_principal_ids` | `list(string)` | `[]` | Principals granted Azure AI Developer on the hub, and Cognitive Services OpenAI User plus Search Index Data Contributor on the account and search service. Put your data science team group here. |
| `ai_services_allowed_ip_rules` | `list(string)` | `[]` | Public IPs allowed through the AI Services firewall. Empty leaves it open. |
| `ai_services_enabled` | `bool` | `true` | Create an AI Services (or Azure OpenAI) account with model deployments. This is what your application calls. |
| `ai_services_kind` | `string` | `AIServices` | Account kind: AIServices for the multi-service Foundry resource, or OpenAI for an Azure OpenAI-only account. |
| `ai_services_local_auth_enabled` | `bool` | `true` | Allow API key auth on the AI Services account. Set false to require Entra ID tokens. |
| `application_principal_ids` | `list(string)` | `[]` | Principals granted the runtime roles an application needs: Cognitive Services OpenAI User and Search Index Data Reader. Use your app's managed identity principal IDs. |
| `foundry_container_registry_id` | `string` | `null` | Registry for custom Foundry environment images. Needed for prompt flow deployments; reuse the one from aks-platform if you have it. |
| `foundry_hub_enabled` | `bool` | `false` | Create an AI Foundry hub and projects. The hub is the collaborative workspace for |
| `foundry_managed_network_isolation_mode` | `string` | `Disabled` | Managed VNet isolation for Foundry compute: Disabled, AllowInternetOutbound, or AllowOnlyApprovedOutbound. Note that provisioning a managed network takes tens of minutes. |
| `foundry_projects` | `map(object({ friendly_name = optional...` | `{}` | Projects to create under the hub, keyed by project name. Each project is a unit of team isolation with its own connections and access control. |
| `grant_ai_services_search_access` | `bool` | `true` | Grant the AI Services identity reader access to the search service, and the search identity access to the AI Services account. This is what makes Azure OpenAI "on your data" work without keys. |
| `model_deployments` | `map(object({ model_name = string mode...` | `{ "gpt-4o-mini" = { model_n...` | Model deployments keyed by deployment name. The key is what your application passes |
| `search_enabled` | `bool` | `true` | Create an AI Search service for retrieval. Needed for any RAG pipeline that indexes your own documents. |
| `search_partition_count` | `number` | `1` | Search partitions. Must be 1, 2, 3, 4, 6, or 12. |
| `search_replica_count` | `number` | `1` | Search replicas. Two or more are required for a query SLA. |
| `search_semantic_sku` | `string` | `free` | Semantic ranker tier: free, standard, or null to disable. Semantic reranking materially improves RAG answer quality. |
| `search_sku` | `string` | `standard` | Search SKU: free, basic, standard, and up. Cannot be changed after creation. |

## Outputs

| Name | Description |
|---|---|
| `ai_services_endpoint` | AI Services endpoint URL, or null when disabled. Configure your SDK client with this. |
| `ai_services_id` | AI Services account resource ID, or null when disabled. |
| `ai_services_identity_principal_id` | Principal ID of the AI Services identity, or null. |
| `foundry_hub_id` | AI Foundry hub resource ID, or null when the hub is disabled. |
| `foundry_hub_name` | AI Foundry hub name, or null when disabled. |
| `foundry_project_identity_principal_ids` | Map of Foundry project name to its identity principal ID. Grant these access to any data source the project reads. |
| `foundry_project_ids` | Map of Foundry project name to resource ID. |
| `model_deployment_names` | Deployment names available on the account. Pass one of these as the deployment parameter. |
| `search_endpoint` | AI Search endpoint URL, or null when disabled. |
| `search_id` | AI Search service resource ID, or null when disabled. |
| `search_identity_principal_id` | Principal ID of the search service identity, or null. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
