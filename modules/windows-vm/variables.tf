variable "name" {
  description = "Virtual machine name. Windows computer names are capped at 15 characters."
  type        = string

  validation {
    condition     = length(var.name) <= 15
    error_message = "Windows VM names must be 15 characters or fewer."
  }
}

variable "resource_group_name" {
  description = "Resource group to create the VM and its NIC in."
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

variable "size" {
  description = "VM size. Windows needs more headroom than Linux; Standard_D2s_v5 is a reasonable floor."
  type        = string
  default     = "Standard_D2s_v5"
}

variable "subnet_id" {
  description = "Subnet to attach the primary NIC to."
  type        = string
}

variable "zone" {
  description = "Availability zone: 1, 2, or 3 as a string. Leave null for regional placement."
  type        = string
  default     = null
}

variable "admin_username" {
  description = "Local administrator account name. Azure rejects reserved names including administrator, admin, and guest."
  type        = string
  default     = "azureadmin"
}

variable "admin_password" {
  description = "Local administrator password. Leave null to have Terraform generate one, which is then a sensitive output and, when key_vault_id is set, stored as a secret."
  type        = string
  default     = null
  sensitive   = true
}

variable "key_vault_id" {
  description = "Key Vault to store the generated admin password in. Only used when admin_password is null."
  type        = string
  default     = null
}

variable "os_disk_storage_account_type" {
  description = "OS disk type: Standard_LRS, StandardSSD_LRS, Premium_LRS, or Premium_ZRS."
  type        = string
  default     = "StandardSSD_LRS"
}

variable "os_disk_size_gb" {
  description = "OS disk size in GB. Windows Server images need at least 127."
  type        = number
  default     = 128
}

variable "source_image_reference" {
  description = "Marketplace image to deploy. Defaults to Windows Server 2022 Datacenter Azure Edition."
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = optional(string, "latest")
  })
  default = {
    publisher = "MicrosoftWindowsServer"
    offer     = "WindowsServer"
    sku       = "2022-datacenter-azure-edition"
    version   = "latest"
  }
}

variable "source_image_id" {
  description = "Custom image or gallery version ID. Takes precedence over source_image_reference."
  type        = string
  default     = null
}

variable "data_disks" {
  description = "Managed data disks to create and attach, keyed by logical name. LUNs must be unique within the VM."
  type = map(object({
    size_gb              = number
    lun                  = number
    storage_account_type = optional(string, "StandardSSD_LRS")
    caching              = optional(string, "ReadWrite")
  }))
  default = {}
}

variable "public_ip_enabled" {
  description = "Attach a public IP. Keep false and use Bastion for RDP, since RDP exposed to the internet is scanned and brute-forced continuously."
  type        = bool
  default     = false
}

variable "private_ip_address" {
  description = "Static private IP to assign. Leave null for dynamic allocation."
  type        = string
  default     = null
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

variable "timezone" {
  description = "Windows timezone name, for example UTC or W. Europe Standard Time."
  type        = string
  default     = "UTC"
}

variable "patch_mode" {
  description = "Guest patching mode: Manual, AutomaticByOS, or AutomaticByPlatform."
  type        = string
  default     = "AutomaticByOS"
}

variable "hotpatching_enabled" {
  description = "Enable hotpatching, which applies security updates without a reboot. Requires an Azure Edition image and patch_mode AutomaticByPlatform."
  type        = bool
  default     = false
}

variable "boot_diagnostics_enabled" {
  description = "Enable boot diagnostics on a managed storage account."
  type        = bool
  default     = true
}

variable "monitor_agent_enabled" {
  description = "Install the Azure Monitor Windows Agent extension."
  type        = bool
  default     = false
}

variable "availability_set_id" {
  description = "Availability set to place the VM in. Mutually exclusive with zone."
  type        = string
  default     = null
}
