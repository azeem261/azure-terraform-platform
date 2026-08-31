variable "name" {
  description = "Virtual machine name. Linux hostnames are limited to 64 chars; keep it under 15 for cross-tool sanity."
  type        = string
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
  description = "VM size, e.g. Standard_B2s for dev, Standard_D4s_v5 for general workloads."
  type        = string
  default     = "Standard_B2s"
}

variable "subnet_id" {
  description = "Subnet to attach the primary NIC to."
  type        = string
}

variable "zone" {
  description = "Availability zone (\"1\", \"2\", \"3\"). Leave null for regional (no zone) placement."
  type        = string
  default     = null
}

variable "admin_username" {
  description = "Admin user created on the VM. Azure rejects reserved names such as admin and root."
  type        = string
  default     = "azureuser"
}

variable "admin_ssh_public_key" {
  description = "OpenSSH public key for the admin user. Leave null to have Terraform generate a key pair -- the private key is then exposed as a sensitive output and, if key_vault_id is set, stored as a secret."
  type        = string
  default     = null
}

variable "key_vault_id" {
  description = "Key Vault to store a generated SSH private key in. Only used when admin_ssh_public_key is null. Requires the Terraform identity to hold Key Vault Secrets Officer or higher."
  type        = string
  default     = null
}

variable "os_disk_storage_account_type" {
  description = "OS disk type: Standard_LRS, StandardSSD_LRS, Premium_LRS, or Premium_ZRS."
  type        = string
  default     = "StandardSSD_LRS"
}

variable "os_disk_size_gb" {
  description = "OS disk size in GB. Leave null to use the image default."
  type        = number
  default     = null
}

variable "os_disk_caching" {
  description = "OS disk host caching: None, ReadOnly, or ReadWrite."
  type        = string
  default     = "ReadWrite"
}

variable "source_image_reference" {
  description = "Marketplace image to deploy. Defaults to Ubuntu 24.04 LTS."
  type = object({
    publisher = string
    offer     = string
    sku       = string
    version   = optional(string, "latest")
  })
  default = {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = "latest"
  }
}

variable "source_image_id" {
  description = "Custom image or shared image gallery version ID. Takes precedence over source_image_reference when set."
  type        = string
  default     = null
}

variable "data_disks" {
  description = "Managed data disks to create and attach, keyed by a logical name. LUNs must be unique within the VM."
  type = map(object({
    size_gb              = number
    lun                  = number
    storage_account_type = optional(string, "StandardSSD_LRS")
    caching              = optional(string, "ReadWrite")
  }))
  default = {}
}

variable "public_ip_enabled" {
  description = "Attach a public IP to the VM. Keep false and reach the VM through Bastion or a private path -- a public IP on a VM is the single most common way Azure estates get compromised."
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

variable "custom_data" {
  description = "Cloud-init or shell script content for first boot. Pass the raw text; the module base64-encodes it."
  type        = string
  default     = null
}

variable "patch_mode" {
  description = "Guest patching mode: ImageDefault or AutomaticByPlatform. AutomaticByPlatform hands OS patching to Azure."
  type        = string
  default     = "ImageDefault"
}

variable "boot_diagnostics_enabled" {
  description = "Enable boot diagnostics using a managed storage account, so you can read the serial console when a VM will not boot."
  type        = bool
  default     = true
}

variable "monitor_agent_enabled" {
  description = "Install the Azure Monitor Linux Agent extension. Pair with a data collection rule association to actually ship logs."
  type        = bool
  default     = false
}

variable "availability_set_id" {
  description = "Availability set to place the VM in. Mutually exclusive with zone."
  type        = string
  default     = null
}
