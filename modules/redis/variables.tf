variable "name" {
  description = "Redis cache name. Globally unique."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the cache in."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tags" {
  description = "Tags applied to the cache."
  type        = map(string)
  default     = {}
}

variable "sku_name" {
  description = "SKU: Basic (single node, no SLA), Standard (replicated pair), or Premium (clustering, persistence, VNet injection, zones)."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.sku_name)
    error_message = "sku_name must be Basic, Standard, or Premium."
  }
}

variable "family" {
  description = "Size family: C for Basic and Standard, P for Premium. Must match sku_name."
  type        = string
  default     = "C"
}

variable "capacity" {
  description = "Size within the family. C0 (250 MB) through C6 (53 GB), or P1 (6 GB) through P5 (120 GB). C0 and C1 are shared-core and unsuitable for production latency."
  type        = number
  default     = 1
}

variable "redis_version" {
  description = "Redis major version, e.g. \"6\"."
  type        = string
  default     = "6"
}

variable "minimum_tls_version" {
  description = "Minimum TLS version accepted."
  type        = string
  default     = "1.2"
}

variable "non_ssl_port_enabled" {
  description = "Open the unencrypted port 6379. Keep false and use 6380 with TLS."
  type        = bool
  default     = false
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints. Set false alongside a private endpoint."
  type        = bool
  default     = true
}

variable "access_keys_authentication_enabled" {
  description = "Allow access key authentication. Set false to require Entra ID, which also needs active_directory_authentication_enabled and a client library that supports it."
  type        = bool
  default     = true
}

variable "active_directory_authentication_enabled" {
  description = "Enable Entra ID authentication, so applications connect with a managed identity token instead of an access key."
  type        = bool
  default     = false
}

variable "maxmemory_policy" {
  description = <<-DESC
    Eviction policy when the cache is full:
      volatile-lru   evict least-recently-used keys that have a TTL (the default)
      allkeys-lru    evict least-recently-used keys regardless of TTL
      noeviction     return errors on write instead of evicting

    Use allkeys-lru for a pure cache. Use noeviction only if you are treating Redis as
    a data store and would rather fail writes than lose data, and then make sure the
    client actually handles those errors.
  DESC
  type        = string
  default     = "volatile-lru"
}

variable "maxmemory_reserved" {
  description = "Memory in MB reserved for non-cache operations such as replication. Leave null for the Azure default."
  type        = number
  default     = null
}

variable "maxfragmentationmemory_reserved" {
  description = "Memory in MB reserved to absorb fragmentation. Leave null for the Azure default."
  type        = number
  default     = null
}

variable "shard_count" {
  description = "Shards for Premium clustering. 0 disables clustering. Clustering changes client behaviour: multi-key operations must hash to a single slot."
  type        = number
  default     = 0
}

variable "replicas_per_primary" {
  description = "Read replicas per primary. Premium only."
  type        = number
  default     = null
}

variable "zones" {
  description = "Availability zones, e.g. [\"1\", \"2\", \"3\"]. Premium only."
  type        = list(string)
  default     = []
}

variable "subnet_id" {
  description = "Subnet for VNet injection. Premium only, and the subnet must be empty and dedicated. Prefer a private endpoint on Standard unless you specifically need injection."
  type        = string
  default     = null
}

variable "rdb_backup_enabled" {
  description = "Enable RDB persistence to a storage account. Premium only. Without persistence a restart loses all data."
  type        = bool
  default     = false
}

variable "rdb_backup_frequency" {
  description = "Backup frequency in minutes: 15, 30, 60, 360, 720, or 1440."
  type        = number
  default     = 60
}

variable "rdb_storage_connection_string" {
  description = "Storage account connection string for RDB backups. Required when rdb_backup_enabled is true."
  type        = string
  default     = null
  sensitive   = true
}

variable "patch_schedule" {
  description = "Maintenance windows. Premium only. Azure patches during these; leave empty to let it choose."
  type = list(object({
    day_of_week    = string
    start_hour_utc = optional(number, 2)
  }))
  default = []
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

variable "log_analytics_workspace_id" {
  description = "Workspace to stream cache logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
