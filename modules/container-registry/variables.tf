variable "name" {
  description = "Registry name. Globally unique, 5-50 alphanumeric characters, no dashes."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9]{5,50}$", var.name))
    error_message = "Registry name must be 5-50 alphanumeric characters with no dashes or underscores."
  }
}

variable "resource_group_name" {
  description = "Resource group to create the registry in."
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
  description = "Registry SKU: Basic, Standard, or Premium. Private endpoints, geo-replication, firewall rules, zone redundancy and customer-managed keys are all Premium-only."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Basic", "Standard", "Premium"], var.sku)
    error_message = "sku must be Basic, Standard, or Premium."
  }
}

variable "admin_enabled" {
  description = "Enable the built-in admin username and password. Keep false and use Entra ID or managed identity; the admin account is a shared credential nobody rotates."
  type        = bool
  default     = false
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints. Set false only alongside a private endpoint, and remember your build agents need a path to push."
  type        = bool
  default     = true
}

variable "zone_redundancy_enabled" {
  description = "Spread the registry across availability zones. Premium only, and cannot be changed after creation."
  type        = bool
  default     = false
}

variable "anonymous_pull_enabled" {
  description = "Allow unauthenticated pulls. Standard and Premium only. Leave false unless you are deliberately publishing public images."
  type        = bool
  default     = false
}

variable "data_endpoint_enabled" {
  description = "Use dedicated data endpoints per region, which narrows the firewall rules clients need. Premium only."
  type        = bool
  default     = false
}

variable "network_rule_bypass_option" {
  description = "Whether trusted Azure services bypass the firewall: AzureServices or None. AzureServices is needed for ACR Tasks and several first-party integrations."
  type        = string
  default     = "AzureServices"
}

variable "network_rule_default_action" {
  description = "Firewall action for unmatched traffic: Allow or Deny. Premium only."
  type        = string
  default     = "Allow"
}

variable "allowed_ip_rules" {
  description = "Public IP or CIDR ranges allowed through the registry firewall. Premium only."
  type        = list(string)
  default     = []
}

variable "georeplications" {
  description = "Additional regions to replicate to, keyed by region name. Premium only. Never include the registry home region."
  type = map(object({
    zone_redundancy_enabled   = optional(bool, false)
    regional_endpoint_enabled = optional(bool, true)
  }))
  default = {}
}

variable "retention_policy_days" {
  description = "Days untagged manifests are kept before automatic deletion. Premium only. Set 0 to keep untagged manifests forever, which is how registries quietly grow to terabytes."
  type        = number
  default     = 30
}

variable "trust_policy_enabled" {
  description = "Require content trust (signed images). Premium only."
  type        = bool
  default     = false
}

variable "quarantine_policy_enabled" {
  description = "Hold newly pushed images in quarantine until they pass scanning. Premium only."
  type        = bool
  default     = false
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
  description = "RBAC grants scoped to this registry, keyed by logical name. AcrPull for consumers, AcrPush for CI, e.g. { pipeline = { role_definition_name = \"AcrPush\", principal_id = \"<object-id>\" } }."
  type = map(object({
    role_definition_name = string
    principal_id         = string
    principal_type       = optional(string, "ServicePrincipal")
  }))
  default = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream registry logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
