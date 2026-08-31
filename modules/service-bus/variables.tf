variable "namespace_name" {
  description = "Service Bus namespace name. Globally unique."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the namespace in."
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
  description = "Namespace SKU: Basic, Standard, or Premium. Basic supports queues only -- no topics, no sessions. Premium adds private endpoints, VNet rules and predictable latency."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.sku)
    error_message = "sku must be Basic, Standard, or Premium."
  }
}

variable "capacity" {
  description = "Messaging units for Premium (1, 2, 4, 8, or 16). Ignored on Basic and Standard."
  type        = number
  default     = 1
}

variable "premium_messaging_partitions" {
  description = "Partitions for a Premium namespace (1, 2, or 4). Fixed at creation."
  type        = number
  default     = 1
}

variable "local_auth_enabled" {
  description = "Allow SAS key authentication. Set false to require Entra ID only."
  type        = bool
  default     = true
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints."
  type        = bool
  default     = true
}

variable "minimum_tls_version" {
  description = "Minimum TLS version accepted."
  type        = string
  default     = "1.2"
}

variable "network_rules_default_action" {
  description = "Firewall action for unmatched traffic: Allow or Deny. Premium only."
  type        = string
  default     = "Allow"
}

variable "allowed_ip_rules" {
  description = "Public IPs or CIDRs allowed through the namespace firewall. Premium only."
  type        = list(string)
  default     = []
}

variable "queues" {
  description = <<-DESC
    Queues keyed by queue name.

    The settings that matter operationally:
      - max_delivery_count with dead_lettering_on_message_expiration gives you a
        poison-message path instead of infinite redelivery.
      - requires_session enforces ordered processing per session ID, at the cost of
        one consumer per session.
      - lock_duration must exceed your handler's worst-case processing time, or the
        message is redelivered while you are still working on it.
  DESC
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

variable "topics" {
  description = "Topics keyed by topic name, each with its subscriptions. A subscription filter uses SQL syntax, e.g. \"eventType = 'OrderPlaced'\"; omit it to receive everything."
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

variable "role_assignments" {
  description = "RBAC grants scoped to the namespace, keyed by logical name. Common roles: \"Azure Service Bus Data Sender\", \"Azure Service Bus Data Receiver\"."
  type = map(object({
    role_definition_name = string
    principal_id         = string
    principal_type       = optional(string, "ServicePrincipal")
  }))
  default = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream namespace logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
