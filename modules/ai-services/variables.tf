variable "name" {
  description = "AI Services account name. Must be globally unique when custom_subdomain_name is derived from it."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the account in."
  type        = string
}

variable "location" {
  description = "Azure region. Model availability varies sharply by region -- check the model you need is offered there before choosing."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "kind" {
  description = "Account kind: AIServices for a multi-service Foundry resource, or OpenAI for an Azure OpenAI-only account. AIServices is the current default for new work."
  type        = string
  default     = "AIServices"

  validation {
    condition     = contains(["AIServices", "OpenAI"], var.kind)
    error_message = "kind must be AIServices or OpenAI."
  }
}

variable "sku_name" {
  description = "Pricing SKU. S0 is standard pay-as-you-go."
  type        = string
  default     = "S0"
}

variable "custom_subdomain_name" {
  description = "Custom subdomain, required for token-based (Entra ID) authentication and for private endpoints. Defaults to the account name."
  type        = string
  default     = null
}

variable "local_authentication_enabled" {
  description = "Allow API key authentication. Set false to force Entra ID tokens, which removes a whole class of leaked-key incidents."
  type        = bool
  default     = true
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints."
  type        = bool
  default     = true
}

variable "outbound_network_access_restricted" {
  description = "Restrict the account's own outbound network access to allowed FQDNs."
  type        = bool
  default     = false
}

variable "network_acls_default_action" {
  description = "Firewall action for unmatched traffic: Allow or Deny."
  type        = string
  default     = "Allow"

  validation {
    condition     = contains(["Allow", "Deny"], var.network_acls_default_action)
    error_message = "network_acls_default_action must be Allow or Deny."
  }
}

variable "allowed_ip_rules" {
  description = "Public IPs or CIDRs allowed through the account firewall."
  type        = list(string)
  default     = []
}

variable "allowed_subnet_ids" {
  description = "Subnet IDs allowed through the account firewall."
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

variable "deployments" {
  description = <<-DESC
    Model deployments keyed by deployment name. The deployment name is what your
    application passes as the model parameter, so keep it stable across model version
    upgrades.

    sku_name options: GlobalStandard (best availability, data may process in any
    region), DataZoneStandard (data stays in a geography), Standard (regional), or
    ProvisionedManaged for reserved throughput.

    capacity is in thousands of tokens per minute for Standard SKUs. Quota is per
    region per subscription and is the usual reason a deployment fails to create.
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
  default = {}
}

variable "role_assignments" {
  description = "RBAC grants scoped to this account, keyed by logical name. Common roles: \"Cognitive Services OpenAI User\" to call models, \"Cognitive Services User\" for other AI services."
  type = map(object({
    role_definition_name = string
    principal_id         = string
    principal_type       = optional(string, "ServicePrincipal")
  }))
  default = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream request and audit logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
