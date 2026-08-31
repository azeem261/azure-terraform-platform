variable "name" {
  description = "Cosmos DB account name. Globally unique, lowercase, 3-44 chars."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the account in."
  type        = string
}

variable "location" {
  description = "Primary Azure region for the account."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "consistency_level" {
  description = "Default consistency: Session, BoundedStaleness, Strong, ConsistentPrefix, or Eventual. Session is the right default for most applications; Strong forbids multi-region writes."
  type        = string
  default     = "Session"

  validation {
    condition     = contains(["Session", "BoundedStaleness", "Strong", "ConsistentPrefix", "Eventual"], var.consistency_level)
    error_message = "consistency_level must be Session, BoundedStaleness, Strong, ConsistentPrefix, or Eventual."
  }
}

variable "max_staleness_prefix" {
  description = "Maximum lag in operations for BoundedStaleness, 10 to 2147483647."
  type        = number
  default     = 100000
}

variable "max_interval_in_seconds" {
  description = "Maximum lag in seconds for BoundedStaleness, 5 to 86400."
  type        = number
  default     = 300
}

variable "geo_locations" {
  description = "Additional read (or write) regions beyond the primary, keyed by region name. failover_priority must be unique and the primary always holds 0."
  type = map(object({
    failover_priority = number
    zone_redundant    = optional(bool, false)
  }))
  default = {}
}

variable "automatic_failover_enabled" {
  description = "Let Azure fail the account over automatically when a region is unavailable."
  type        = bool
  default     = true
}

variable "multiple_write_locations_enabled" {
  description = "Enable multi-region writes. Incompatible with Strong consistency, and it makes conflict resolution your problem."
  type        = bool
  default     = false
}

variable "serverless_enabled" {
  description = "Use serverless capacity instead of provisioned throughput. Good for spiky or low-volume workloads; it caps at 5000 RU/s per container and rules out autoscale and multi-region writes."
  type        = bool
  default     = false
}

variable "free_tier_enabled" {
  description = "Apply the free tier discount. One account per subscription, and it cannot be changed after creation."
  type        = bool
  default     = false
}

variable "zone_redundant" {
  description = "Make the primary region zone redundant."
  type        = bool
  default     = false
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints."
  type        = bool
  default     = true
}

variable "allowed_ip_ranges" {
  description = "Public IPs or CIDRs allowed through the firewall. Note Cosmos requires specific Azure portal IPs in this list if you want to browse data in the portal."
  type        = list(string)
  default     = []
}

variable "allowed_subnet_ids" {
  description = "Subnet IDs allowed to reach the account. Each needs the Microsoft.AzureCosmosDB service endpoint."
  type        = list(string)
  default     = []
}

variable "local_authentication_disabled" {
  description = "Disable account keys so only Entra ID RBAC works. Note that data-plane RBAC for Cosmos does not cover every SDK operation, so verify your client supports it before enabling."
  type        = bool
  default     = false
}

variable "backup" {
  description = "Backup policy. Continuous backup enables point-in-time restore; Periodic is cheaper. Switching Periodic to Continuous is one-way."
  type = object({
    type                = optional(string, "Periodic")
    interval_in_minutes = optional(number, 240)
    retention_in_hours  = optional(number, 8)
    storage_redundancy  = optional(string, "Geo")
    tier                = optional(string, "Continuous7Days")
  })
  default = {}
}

variable "identity_type" {
  description = "Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type includes UserAssigned."
  type        = list(string)
  default     = []
}

variable "sql_databases" {
  description = "SQL API databases to create, keyed by database name. Set throughput or autoscale_max_throughput for shared database-level throughput, or leave both null and set throughput per container. Both must be null when serverless_enabled is true."
  type = map(object({
    throughput               = optional(number)
    autoscale_max_throughput = optional(number)
  }))
  default = {}
}

variable "sql_containers" {
  description = "SQL API containers, keyed by \"database/container\". partition_key_paths is required and permanent, so choose a key with high cardinality and even write distribution."
  type = map(object({
    partition_key_paths   = list(string)
    partition_key_version = optional(number, 2)

    throughput               = optional(number)
    autoscale_max_throughput = optional(number)

    default_ttl_seconds = optional(number)
    unique_keys         = optional(list(list(string)), [])
  }))
  default = {}

  validation {
    condition = alltrue([
      for key, container in var.sql_containers : length(split("/", key)) == 2
    ])
    error_message = "sql_containers keys must be in the form \"database/container\"."
  }
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream account logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
