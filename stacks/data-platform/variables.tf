variable "foundation" {
  description = "Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root."
  type = object({
    resource_group_name          = string
    location                     = string
    tags                         = map(string)
    names                        = map(string)
    subnet_ids                   = map(string)
    log_analytics_workspace_id   = optional(string)
    key_vault_id                 = optional(string)
    private_dns_zone_ids         = optional(map(string), {})
    well_known_private_dns_zones = optional(map(string), {})
  })
}

variable "postgresql_enabled" {
  description = "Deploy a PostgreSQL flexible server."
  type        = bool
  default     = false
}

variable "postgresql_version" {
  description = "PostgreSQL major version as a string, e.g. \"16\"."
  type        = string
  default     = "16"
}

variable "postgresql_sku_name" {
  description = "Compute SKU. B_Standard_B1ms for dev, GP_Standard_D2ds_v5 for general purpose. Burstable (B_) SKUs cannot use high availability."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "postgresql_storage_mb" {
  description = "Storage in MB. Can grow but never shrink."
  type        = number
  default     = 32768
}

variable "postgresql_private_access_enabled" {
  description = "Deploy the server VNet-integrated into the data subnet. This choice is permanent -- a server cannot move between private and public access."
  type        = bool
  default     = true
}

variable "postgresql_high_availability_mode" {
  description = "High availability: ZoneRedundant, SameZone, or null. Unsupported on Burstable SKUs."
  type        = string
  default     = null
}

variable "postgresql_backup_retention_days" {
  description = "Backup retention in days (7-35)."
  type        = number
  default     = 7
}

variable "postgresql_databases" {
  description = "Databases to create, keyed by name."
  type = map(object({
    charset   = optional(string, "UTF8")
    collation = optional(string, "en_US.utf8")
  }))
  default = {}
}

variable "postgresql_configurations" {
  description = "Server parameters, e.g. { \"max_connections\" = \"200\" }."
  type        = map(string)
  default     = {}
}

variable "postgresql_entra_administrator" {
  description = "Entra ID principal made server administrator, e.g. { object_id = \"...\", principal_name = \"platform-dba\", principal_type = \"Group\" }."
  type = object({
    object_id      = string
    principal_name = string
    principal_type = optional(string, "Group")
  })
  default = null
}

variable "cosmosdb_enabled" {
  description = "Deploy a Cosmos DB account."
  type        = bool
  default     = false
}

variable "cosmosdb_serverless" {
  description = "Use serverless capacity. Good for spiky or low-volume workloads; rules out autoscale and multi-region writes."
  type        = bool
  default     = true
}

variable "cosmosdb_consistency_level" {
  description = "Default consistency level. Session suits most applications."
  type        = string
  default     = "Session"
}

variable "cosmosdb_databases" {
  description = "SQL API databases keyed by name. Leave throughput null when serverless."
  type = map(object({
    throughput               = optional(number)
    autoscale_max_throughput = optional(number)
  }))
  default = {}
}

variable "cosmosdb_containers" {
  description = "Containers keyed by \"database/container\". The partition key is permanent, so choose one with high cardinality and even write distribution."
  type = map(object({
    partition_key_paths   = list(string)
    partition_key_version = optional(number, 2)

    throughput               = optional(number)
    autoscale_max_throughput = optional(number)

    default_ttl_seconds = optional(number)
    unique_keys         = optional(list(list(string)), [])
  }))
  default = {}
}

variable "eventhub_enabled" {
  description = "Deploy an Event Hubs namespace."
  type        = bool
  default     = false
}

variable "eventhub_sku" {
  description = "Namespace SKU: Basic, Standard, or Premium."
  type        = string
  default     = "Standard"
}

variable "eventhub_capacity" {
  description = "Throughput units (Basic and Standard) or processing units (Premium)."
  type        = number
  default     = 1
}

variable "event_hubs" {
  description = "Event hubs keyed by name. partition_count caps consumer parallelism and cannot be raised on Basic or Standard, so size it for peak."
  type = map(object({
    partition_count   = optional(number, 4)
    message_retention = optional(number, 1)

    consumer_groups = optional(list(string), [])

    capture_enabled             = optional(bool, false)
    capture_storage_account_id  = optional(string)
    capture_blob_container_name = optional(string)
    capture_interval_in_seconds = optional(number, 300)
    capture_size_limit_in_bytes = optional(number, 314572800)
    capture_skip_empty_archives = optional(bool, true)
  }))
  default = {}
}

variable "private_endpoints_enabled" {
  description = "Create private endpoints for the data services in the endpoints subnet, with DNS registration in the matching privatelink zones. Requires those zones to exist in the foundation."
  type        = bool
  default     = false
}

variable "service_bus_enabled" {
  description = "Deploy a Service Bus namespace. Use this over Event Hubs when you need per-message handling, ordering, dead-lettering or pub/sub topics rather than a high-throughput event stream."
  type        = bool
  default     = false
}

variable "service_bus_sku" {
  description = "Namespace SKU: Basic (queues only), Standard, or Premium (private endpoints, VNet rules, predictable latency)."
  type        = string
  default     = "Standard"
}

variable "service_bus_capacity" {
  description = "Messaging units for Premium (1, 2, 4, 8, or 16). Ignored on Basic and Standard."
  type        = number
  default     = 1
}

variable "service_bus_queues" {
  description = "Queues keyed by name. See the service-bus module for the full field list; the defaults dead-letter on expiry after 10 delivery attempts."
  type = map(object({
    max_size_in_megabytes = optional(number, 1024)
    default_message_ttl   = optional(string)
    lock_duration         = optional(string, "PT1M")

    max_delivery_count                      = optional(number, 10)
    dead_lettering_on_message_expiration    = optional(bool, true)
    requires_duplicate_detection            = optional(bool, false)
    duplicate_detection_history_time_window = optional(string, "PT10M")
    requires_session                        = optional(bool, false)
    partitioning_enabled                    = optional(bool, false)
    batched_operations_enabled              = optional(bool, true)
    express_enabled                         = optional(bool, false)
  }))
  default = {}
}

variable "service_bus_topics" {
  description = "Topics with their subscriptions, keyed by topic name. A subscription sql_filter uses SQL syntax, e.g. \"eventType = 'OrderPlaced'\"."
  type = map(object({
    max_size_in_megabytes        = optional(number, 1024)
    default_message_ttl          = optional(string)
    requires_duplicate_detection = optional(bool, false)
    partitioning_enabled         = optional(bool, false)
    batched_operations_enabled   = optional(bool, true)

    subscriptions = optional(map(object({
      max_delivery_count                        = optional(number, 10)
      lock_duration                             = optional(string, "PT1M")
      dead_lettering_on_message_expiration      = optional(bool, true)
      dead_lettering_on_filter_evaluation_error = optional(bool, true)
      requires_session                          = optional(bool, false)
      default_message_ttl                       = optional(string)
      sql_filter                                = optional(string)
    })), {})
  }))
  default = {}
}

variable "redis_enabled" {
  description = "Deploy an Azure Cache for Redis."
  type        = bool
  default     = false
}

variable "redis_sku_name" {
  description = "Basic (single node, no SLA), Standard (replicated pair), or Premium (clustering, persistence, zones)."
  type        = string
  default     = "Standard"
}

variable "redis_family" {
  description = "Size family: C for Basic and Standard, P for Premium."
  type        = string
  default     = "C"
}

variable "redis_capacity" {
  description = "Size within the family. C0 and C1 are shared-core and unsuitable for production latency. Note that scaling down is not supported."
  type        = number
  default     = 1
}

variable "redis_maxmemory_policy" {
  description = "Eviction policy: volatile-lru, allkeys-lru, or noeviction. Use allkeys-lru for a pure cache."
  type        = string
  default     = "volatile-lru"
}

variable "redis_entra_auth_enabled" {
  description = "Enable Entra ID authentication so applications connect with a managed identity token instead of an access key."
  type        = bool
  default     = false
}
