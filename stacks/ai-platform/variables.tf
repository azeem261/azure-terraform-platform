variable "foundation" {
  description = "Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root."
  type = object({
    resource_group_name        = string
    location                   = string
    tags                       = map(string)
    names                      = map(string)
    subnet_ids                 = optional(map(string), {})
    log_analytics_workspace_id = optional(string)
    key_vault_id               = optional(string)
    storage_account_id         = optional(string)
    application_insights_id    = optional(string)
    private_dns_zone_ids       = optional(map(string), {})
  })
}

variable "ai_services_enabled" {
  description = "Create an AI Services (or Azure OpenAI) account with model deployments. This is what your application calls."
  type        = bool
  default     = true
}

variable "ai_services_kind" {
  description = "Account kind: AIServices for the multi-service Foundry resource, or OpenAI for an Azure OpenAI-only account."
  type        = string
  default     = "AIServices"
}

variable "model_deployments" {
  description = <<-DESC
    Model deployments keyed by deployment name. The key is what your application passes
    as the deployment or model parameter, so keep it stable across version upgrades.

    Defaults deploy a general chat model and an embedding model, which is the minimum
    for a RAG application. Check the models are available in your region first, and
    remember capacity is quota-bound per region per subscription.
  DESC
  type = map(object({
    model_name    = string
    model_version = optional(string)
    model_format  = optional(string, "OpenAI")

    sku_name = optional(string, "GlobalStandard")
    capacity = optional(number, 10)

    version_upgrade_option     = optional(string, "OnceNewDefaultVersionAvailable")
    rai_policy_name            = optional(string)
    dynamic_throttling_enabled = optional(bool, false)
  }))
  default = {
    "gpt-4o-mini" = {
      model_name = "gpt-4o-mini"
      capacity   = 30
    }
    "text-embedding-3-large" = {
      model_name = "text-embedding-3-large"
      capacity   = 30
    }
  }
}

variable "ai_services_local_auth_enabled" {
  description = "Allow API key auth on the AI Services account. Set false to require Entra ID tokens."
  type        = bool
  default     = true
}

variable "ai_services_allowed_ip_rules" {
  description = "Public IPs allowed through the AI Services firewall. Empty leaves it open."
  type        = list(string)
  default     = []
}

variable "search_enabled" {
  description = "Create an AI Search service for retrieval. Needed for any RAG pipeline that indexes your own documents."
  type        = bool
  default     = true
}

variable "search_sku" {
  description = "Search SKU: free, basic, standard, and up. Cannot be changed after creation."
  type        = string
  default     = "standard"
}

variable "search_semantic_sku" {
  description = "Semantic ranker tier: free, standard, or null to disable. Semantic reranking materially improves RAG answer quality."
  type        = string
  default     = "free"
}

variable "search_replica_count" {
  description = "Search replicas. Two or more are required for a query SLA."
  type        = number
  default     = 1
}

variable "search_partition_count" {
  description = "Search partitions. Must be 1, 2, 3, 4, 6, or 12."
  type        = number
  default     = 1
}

variable "foundry_hub_enabled" {
  description = <<-DESC
    Create an AI Foundry hub and projects. The hub is the collaborative workspace for
    prompt flow, evaluations and fine-tuning.

    Requires a Key Vault and storage account (taken from the foundation), and the hub
    identity is granted access to both. If you only need to call models from an
    application, leave this off -- ai_services_enabled alone is enough.
  DESC
  type        = bool
  default     = false
}

variable "foundry_projects" {
  description = "Projects to create under the hub, keyed by project name. Each project is a unit of team isolation with its own connections and access control."
  type = map(object({
    friendly_name = optional(string)
    description   = optional(string)

    identity_type = optional(string, "SystemAssigned")
    identity_ids  = optional(list(string), [])

    high_business_impact_enabled = optional(bool, false)
  }))
  default = {}
}

variable "foundry_container_registry_id" {
  description = "Registry for custom Foundry environment images. Needed for prompt flow deployments; reuse the one from aks-platform if you have it."
  type        = string
  default     = null
}

variable "foundry_managed_network_isolation_mode" {
  description = "Managed VNet isolation for Foundry compute: Disabled, AllowInternetOutbound, or AllowOnlyApprovedOutbound. Note that provisioning a managed network takes tens of minutes."
  type        = string
  default     = "Disabled"
}

variable "ai_developer_principal_ids" {
  description = "Principals granted Azure AI Developer on the hub, and Cognitive Services OpenAI User plus Search Index Data Contributor on the account and search service. Put your data science team group here."
  type        = list(string)
  default     = []
}

variable "application_principal_ids" {
  description = "Principals granted the runtime roles an application needs: Cognitive Services OpenAI User and Search Index Data Reader. Use your app's managed identity principal IDs."
  type        = list(string)
  default     = []
}

variable "grant_ai_services_search_access" {
  description = "Grant the AI Services identity reader access to the search service, and the search identity access to the AI Services account. This is what makes Azure OpenAI \"on your data\" work without keys."
  type        = bool
  default     = true
}
