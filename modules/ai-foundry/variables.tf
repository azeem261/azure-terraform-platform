variable "name" {
  description = "AI Foundry hub name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the hub and projects in."
  type        = string
}

variable "location" {
  description = "Azure region. Must match the region of the key vault and storage account passed in."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "friendly_name" {
  description = "Display name shown in the Foundry portal. Defaults to the hub name."
  type        = string
  default     = null
}

variable "description" {
  description = "Description shown in the Foundry portal."
  type        = string
  default     = null
}

variable "key_vault_id" {
  description = "Key Vault the hub stores connection secrets in. Required. Create it with the key-vault module; purge protection is recommended because the hub keeps credentials here."
  type        = string
}

variable "storage_account_id" {
  description = "Storage account backing hub and project artifacts (datasets, prompt flow runs, model outputs). Required."
  type        = string
}

variable "container_registry_id" {
  description = "Container registry for custom environment images. Needed for prompt flow deployments and custom training images. Premium SKU is required when the hub uses a managed VNet."
  type        = string
  default     = null
}

variable "application_insights_id" {
  description = "Application Insights component for tracing and evaluation telemetry. Strongly recommended: without it, prompt flow traces have nowhere to go."
  type        = string
  default     = null
}

variable "identity_type" {
  description = "Hub identity: SystemAssigned, UserAssigned, or SystemAssigned+UserAssigned. The hub identity is what accesses your storage and key vault, so it needs role assignments on both."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type includes UserAssigned."
  type        = list(string)
  default     = []
}

variable "primary_user_assigned_identity" {
  description = "Which user-assigned identity the hub uses by default. Required when identity_type is UserAssigned and more than one identity is supplied."
  type        = string
  default     = null
}

variable "public_network_access" {
  description = "Public network access for the hub: Enabled or Disabled. Disabled requires private endpoints for the hub and its dependencies."
  type        = string
  default     = "Enabled"
}

variable "managed_network_isolation_mode" {
  description = <<-DESC
    Managed VNet isolation for compute the hub creates:
      Disabled                    - no managed network
      AllowInternetOutbound       - managed VNet, outbound internet permitted
      AllowOnlyApprovedOutbound   - managed VNet, only approved FQDNs and private endpoints

    AllowOnlyApprovedOutbound is the hardened option, but note that provisioning the
    managed network is slow (tens of minutes) and every outbound dependency then needs
    an explicit rule, including pip and container registries.
  DESC
  type        = string
  default     = "Disabled"

  validation {
    condition     = contains(["Disabled", "AllowInternetOutbound", "AllowOnlyApprovedOutbound"], var.managed_network_isolation_mode)
    error_message = "managed_network_isolation_mode must be Disabled, AllowInternetOutbound, or AllowOnlyApprovedOutbound."
  }
}

variable "high_business_impact_enabled" {
  description = "Mark the hub as high business impact, which reduces the diagnostic data Microsoft collects. Cannot be changed after creation."
  type        = bool
  default     = false
}

variable "projects" {
  description = "Foundry projects to create under the hub, keyed by project name. Projects are the unit of team isolation: each gets its own connections, deployments and access control."
  type = map(object({
    friendly_name = optional(string)
    description   = optional(string)

    identity_type = optional(string, "SystemAssigned")
    identity_ids  = optional(list(string), [])

    high_business_impact_enabled = optional(bool, false)
  }))
  default = {}
}

variable "hub_role_assignments" {
  description = "RBAC grants scoped to the hub, keyed by logical name. Common roles: \"Azure AI Developer\" for engineers, \"Azure AI Administrator\" for platform owners."
  type = map(object({
    role_definition_name = string
    principal_id         = string
    principal_type       = optional(string)
  }))
  default = {}
}

variable "grant_hub_identity_dependency_access" {
  description = "Grant the hub identity the role assignments it needs on the storage account, key vault and registry passed in. Leave true unless you manage those grants elsewhere -- without them the hub provisions but fails on first use."
  type        = bool
  default     = true
}
