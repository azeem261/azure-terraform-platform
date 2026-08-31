variable "name" {
  description = "Key Vault name. Globally unique, 3-24 chars, alphanumerics and dashes only."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z][a-zA-Z0-9-]{1,22}[a-zA-Z0-9]$", var.name))
    error_message = "Key Vault name must be 3-24 characters, start with a letter, end alphanumeric, and contain only letters, digits and dashes."
  }
}

variable "resource_group_name" {
  description = "Resource group to create the vault in."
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

variable "tenant_id" {
  description = "Entra ID tenant that owns the vault. Defaults to the tenant of the credentials running Terraform."
  type        = string
  default     = null
}

variable "sku_name" {
  description = "Vault SKU: standard, or premium for HSM-backed keys."
  type        = string
  default     = "standard"

  validation {
    condition     = contains(["standard", "premium"], var.sku_name)
    error_message = "sku_name must be standard or premium."
  }
}

variable "rbac_authorization_enabled" {
  description = "Use Azure RBAC for data-plane authorisation instead of legacy access policies. Keep this true; access policies are effectively deprecated."
  type        = bool
  default     = true
}

variable "purge_protection_enabled" {
  description = <<-DESC
    Prevent permanent deletion of the vault and its contents until the soft-delete
    window expires. Turn this ON for prod. Note it is irreversible once enabled, and
    it means `terraform destroy` leaves the vault name reserved for
    soft_delete_retention_days -- which is exactly why it defaults to false for
    ephemeral dev and test stacks.
  DESC
  type        = bool
  default     = false
}

variable "soft_delete_retention_days" {
  description = "Days a deleted vault or secret stays recoverable (7-90). Low values let you recycle vault names quickly in dev; prod should use 90."
  type        = number
  default     = 7

  validation {
    condition     = var.soft_delete_retention_days >= 7 && var.soft_delete_retention_days <= 90
    error_message = "soft_delete_retention_days must be between 7 and 90."
  }
}

variable "enabled_for_disk_encryption" {
  description = "Allow Azure Disk Encryption to retrieve secrets and unwrap keys from this vault."
  type        = bool
  default     = false
}

variable "enabled_for_deployment" {
  description = "Allow Azure VMs to retrieve certificates stored as secrets from this vault."
  type        = bool
  default     = false
}

variable "enabled_for_template_deployment" {
  description = "Allow ARM/Bicep template deployments to retrieve secrets from this vault."
  type        = bool
  default     = false
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints. Set false when the vault is only reached through a private endpoint. Note your Terraform runner must retain a network path, or applies that touch secrets will fail."
  type        = bool
  default     = true
}

variable "network_acls_default_action" {
  description = "Action for traffic matching no rule: Deny (recommended) or Allow. Combine Deny with allowed_ip_rules and allowed_subnet_ids."
  type        = string
  default     = "Allow"

  validation {
    condition     = contains(["Allow", "Deny"], var.network_acls_default_action)
    error_message = "network_acls_default_action must be Allow or Deny."
  }
}

variable "network_acls_bypass" {
  description = "Traffic allowed to bypass the network rules: AzureServices or None."
  type        = string
  default     = "AzureServices"
}

variable "allowed_ip_rules" {
  description = "Public IPs or CIDR ranges allowed through the vault firewall, e.g. your build agent egress IPs."
  type        = list(string)
  default     = []
}

variable "allowed_subnet_ids" {
  description = "Subnet IDs allowed through the vault firewall. Each subnet needs the Microsoft.KeyVault service endpoint enabled."
  type        = list(string)
  default     = []
}

variable "secrets" {
  description = <<-DESC
    Secrets to seed into the vault, keyed by secret name. Intended for bootstrapping
    values Terraform already holds (generated passwords, connection strings), not for
    hand-typed credentials -- anything you pass here lands in Terraform state.
    Prefer having the application write its own secrets, or set values out of band.
  DESC
  type = map(object({
    value           = string
    content_type    = optional(string)
    expiration_date = optional(string)
  }))
  default   = {}
  sensitive = true
}

variable "role_assignments" {
  description = "Data-plane RBAC grants on the vault, keyed by a logical name, e.g. { platform_admins = { role_definition_name = \"Key Vault Administrator\", principal_id = \"<object-id>\" } }."
  type = map(object({
    role_definition_name = string
    principal_id         = string
    principal_type       = optional(string)
  }))
  default = {}
}

variable "grant_current_principal_admin" {
  description = "Grant the identity running Terraform the Key Vault Administrator role on this vault. Needed for the same apply to also create `secrets` when RBAC authorisation is on."
  type        = bool
  default     = false
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream vault audit logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
