variable "name" {
  description = "Storage account name. Globally unique, 3-24 chars, lowercase letters and digits only."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.name))
    error_message = "Storage account name must be 3-24 lowercase alphanumeric characters with no dashes."
  }
}

variable "resource_group_name" {
  description = "Resource group to create the account in."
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

variable "account_tier" {
  description = "Performance tier: Standard or Premium."
  type        = string
  default     = "Standard"
}

variable "account_replication_type" {
  description = "Replication: LRS, ZRS, GRS, RAGRS, GZRS, or RAGZRS. ZRS or better for prod."
  type        = string
  default     = "LRS"

  validation {
    condition     = contains(["LRS", "ZRS", "GRS", "RAGRS", "GZRS", "RAGZRS"], var.account_replication_type)
    error_message = "account_replication_type must be one of LRS, ZRS, GRS, RAGRS, GZRS, RAGZRS."
  }
}

variable "account_kind" {
  description = "Account kind. StorageV2 for general purpose; BlockBlobStorage for premium block blobs."
  type        = string
  default     = "StorageV2"
}

variable "access_tier" {
  description = "Default blob access tier: Hot or Cool."
  type        = string
  default     = "Hot"
}

variable "is_hns_enabled" {
  description = "Enable hierarchical namespace (Data Lake Storage Gen2). Cannot be changed after creation."
  type        = bool
  default     = false
}

variable "min_tls_version" {
  description = "Minimum TLS version accepted. Leave at TLS1_2 unless a legacy client forces otherwise."
  type        = string
  default     = "TLS1_2"
}

variable "shared_access_key_enabled" {
  description = "Allow authentication with the account access keys. Prefer false and use Entra ID / managed identity, but note that some services (and `azurerm_storage_container` data-plane calls) still need keys."
  type        = bool
  default     = true
}

variable "allow_nested_items_to_be_public" {
  description = "Permit containers and blobs to be configured for anonymous public access. Keep false unless you are deliberately hosting public assets."
  type        = bool
  default     = false
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints. When set false, Terraform itself loses the data-plane path, so create containers in a separate apply or from inside the network."
  type        = bool
  default     = true
}

variable "network_rules_default_action" {
  description = "Firewall action for unmatched traffic: Allow or Deny. Deny plus explicit rules is the hardened posture."
  type        = string
  default     = "Allow"

  validation {
    condition     = contains(["Allow", "Deny"], var.network_rules_default_action)
    error_message = "network_rules_default_action must be Allow or Deny."
  }
}

variable "network_rules_bypass" {
  description = "Traffic categories allowed to bypass the firewall: any of AzureServices, Logging, Metrics, None."
  type        = list(string)
  default     = ["AzureServices"]
}

variable "allowed_ip_rules" {
  description = "Public IPs or CIDR ranges allowed through the firewall. Azure rejects private RFC1918 ranges here."
  type        = list(string)
  default     = []
}

variable "allowed_subnet_ids" {
  description = "Subnet IDs allowed through the firewall. Each needs the Microsoft.Storage service endpoint enabled."
  type        = list(string)
  default     = []
}

variable "containers" {
  description = "Blob containers to create, keyed by container name. access_type should stay private in nearly all cases."
  type = map(object({
    access_type = optional(string, "private")
    metadata    = optional(map(string), {})
  }))
  default = {}
}

variable "queues" {
  description = "Storage queues to create, by name."
  type        = list(string)
  default     = []
}

variable "tables" {
  description = "Storage tables to create, by name."
  type        = list(string)
  default     = []
}

variable "file_shares" {
  description = "File shares to create, keyed by share name, with quota in GB."
  type = map(object({
    quota_gb = optional(number, 100)
  }))
  default = {}
}

variable "blob_versioning_enabled" {
  description = "Keep previous versions of blobs. Recommended for anything holding state."
  type        = bool
  default     = true
}

variable "blob_change_feed_enabled" {
  description = "Record an ordered log of all blob changes."
  type        = bool
  default     = false
}

variable "blob_delete_retention_days" {
  description = "Days deleted blobs remain recoverable (1-365). Set 0 to disable soft delete."
  type        = number
  default     = 7
}

variable "container_delete_retention_days" {
  description = "Days deleted containers remain recoverable (1-365). Set 0 to disable."
  type        = number
  default     = 7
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
  description = "Workspace to stream blob diagnostics to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
