variable "name" {
  description = "Search service name. Globally unique, lowercase letters, digits and dashes, 2-60 chars."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the service in."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "sku" {
  description = "Service SKU: free, basic, standard, standard2, standard3, storage_optimized_l1, or storage_optimized_l2. Semantic ranker and private endpoints need basic or above. The SKU cannot be changed after creation."
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["free", "basic", "standard", "standard2", "standard3", "storage_optimized_l1", "storage_optimized_l2"], var.sku)
    error_message = "sku must be one of free, basic, standard, standard2, standard3, storage_optimized_l1, storage_optimized_l2."
  }
}

variable "replica_count" {
  description = "Replicas, which drive query throughput and the read SLA. Two or more are required for a query SLA, three for an indexing SLA."
  type        = number
  default     = 1
}

variable "partition_count" {
  description = "Partitions, which drive index storage and indexing throughput. Must be 1, 2, 3, 4, 6, or 12."
  type        = number
  default     = 1

  validation {
    condition     = contains([1, 2, 3, 4, 6, 12], var.partition_count)
    error_message = "partition_count must be 1, 2, 3, 4, 6, or 12."
  }
}

variable "semantic_search_sku" {
  description = "Semantic ranker tier: free, standard, or null to disable. Required for semantic and hybrid reranking in RAG pipelines."
  type        = string
  default     = null
}

variable "local_authentication_enabled" {
  description = "Allow admin and query API keys. Set false to require Entra ID, which is the better default once your clients support it."
  type        = bool
  default     = true
}

variable "authentication_failure_mode" {
  description = "Response when key auth fails: http401WithBearerChallenge or http403. Only applies when local authentication is enabled."
  type        = string
  default     = null
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints."
  type        = bool
  default     = true
}

variable "allowed_ips" {
  description = "Public IPs or CIDRs allowed to reach the service. An empty list with public access enabled means open to the internet."
  type        = list(string)
  default     = []
}

variable "identity_type" {
  description = "Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None. A system-assigned identity is how indexers reach storage and AI services without keys."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type includes UserAssigned."
  type        = list(string)
  default     = []
}

variable "role_assignments" {
  description = "RBAC grants scoped to this service, keyed by logical name. Common roles: \"Search Index Data Reader\" for query clients, \"Search Index Data Contributor\" for ingestion, \"Search Service Contributor\" to manage indexes."
  type = map(object({
    role_definition_name = string
    principal_id         = string
    principal_type       = optional(string, "ServicePrincipal")
  }))
  default = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream operation logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
