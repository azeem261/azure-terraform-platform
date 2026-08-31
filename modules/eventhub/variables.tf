variable "namespace_name" {
  description = "Event Hubs namespace name. Globally unique."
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
  description = "Namespace SKU: Basic, Standard, or Premium. Basic has no consumer groups beyond the default and no capture. Premium gives resource isolation and private endpoints."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.sku)
    error_message = "sku must be Basic, Standard, or Premium."
  }
}

variable "capacity" {
  description = "Throughput units for Basic and Standard, or processing units for Premium."
  type        = number
  default     = 1
}

variable "auto_inflate_enabled" {
  description = "Automatically raise throughput units under load, up to maximum_throughput_units. Standard only; a cheap guard against throttling during traffic spikes."
  type        = bool
  default     = false
}

variable "maximum_throughput_units" {
  description = "Ceiling for auto-inflate, 1 to 20. Only meaningful when auto_inflate_enabled is true."
  type        = number
  default     = 4
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints."
  type        = bool
  default     = true
}

variable "local_authentication_enabled" {
  description = "Allow SAS key authentication. Set false to require Entra ID only."
  type        = bool
  default     = true
}

variable "minimum_tls_version" {
  description = "Minimum TLS version accepted."
  type        = string
  default     = "1.2"
}

variable "network_rules_default_action" {
  description = "Firewall action for unmatched traffic: Allow or Deny. Premium and Standard only."
  type        = string
  default     = "Allow"
}

variable "allowed_ip_rules" {
  description = "Public IPs or CIDRs allowed through the namespace firewall."
  type        = list(string)
  default     = []
}

variable "allowed_subnet_ids" {
  description = "Subnet IDs allowed through the namespace firewall."
  type        = list(string)
  default     = []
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

variable "event_hubs" {
  description = <<-DESC
    Event hubs to create, keyed by hub name.

    partition_count is fixed at creation for Basic and Standard, and it is the unit of
    consumer parallelism -- one consumer per partition per group is the ceiling. Size
    it for your peak consumer count, not your current one.

    message_retention is in days: up to 1 for Basic, 7 for Standard, 90 for Premium.
  DESC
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

variable "authorization_rules" {
  description = "Namespace-level SAS rules keyed by rule name. Prefer Entra ID RBAC; use these only for clients that cannot do token auth."
  type = map(object({
    listen = optional(bool, true)
    send   = optional(bool, false)
    manage = optional(bool, false)
  }))
  default = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream namespace logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
