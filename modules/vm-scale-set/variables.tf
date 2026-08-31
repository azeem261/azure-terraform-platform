variable "name" {
  description = "Scale set name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the scale set in."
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
  description = "VM size for scale set instances."
  type        = string
  default     = "Standard_B2s"
}

variable "instances" {
  description = "Initial instance count. When autoscale_enabled is true this becomes the starting point and the autoscale rules take over."
  type        = number
  default     = 2
}

variable "subnet_id" {
  description = "Subnet for instance NICs."
  type        = string
}

variable "zones" {
  description = "Availability zones to spread instances across, e.g. [\"1\", \"2\", \"3\"]. Empty means no zonal spread."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "admin_username" {
  description = "Admin user created on each instance."
  type        = string
  default     = "azureuser"
}

variable "admin_ssh_public_key" {
  description = "OpenSSH public key for the admin user. Required: this module does not generate keys, because a scale set is not a scratch box."
  type        = string
}

variable "source_image_reference" {
  description = "Marketplace image for instances. Defaults to Ubuntu 24.04 LTS."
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
  description = "Custom image or gallery version ID. Takes precedence over source_image_reference."
  type        = string
  default     = null
}

variable "os_disk_storage_account_type" {
  description = "OS disk type for instances."
  type        = string
  default     = "StandardSSD_LRS"
}

variable "os_disk_caching" {
  description = "OS disk host caching: None, ReadOnly, or ReadWrite."
  type        = string
  default     = "ReadWrite"
}

variable "custom_data" {
  description = "Cloud-init or shell script run on instance first boot. Raw text; the module base64-encodes it."
  type        = string
  default     = null
}

variable "upgrade_mode" {
  description = "How model changes roll out: Manual, Automatic, or Rolling. Rolling is safest for production but requires a health probe or the application health extension."
  type        = string
  default     = "Manual"

  validation {
    condition     = contains(["Manual", "Automatic", "Rolling"], var.upgrade_mode)
    error_message = "upgrade_mode must be Manual, Automatic, or Rolling."
  }
}

variable "load_balancer_backend_address_pool_ids" {
  description = "Load balancer backend pools to register instances in."
  type        = list(string)
  default     = []
}

variable "application_gateway_backend_address_pool_ids" {
  description = "Application Gateway backend pools to register instances in."
  type        = list(string)
  default     = []
}

variable "health_probe_id" {
  description = "Load balancer probe used to decide instance health. Required when upgrade_mode is Rolling or Automatic unless the application health extension is used."
  type        = string
  default     = null
}

variable "overprovision" {
  description = "Let Azure temporarily create extra instances to speed up scale-out, then delete the slowest. Turn off if instance identity or per-instance licensing matters."
  type        = bool
  default     = true
}

variable "identity_type" {
  description = "Managed identity type: SystemAssigned, UserAssigned, SystemAssigned, UserAssigned, or None."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type includes UserAssigned."
  type        = list(string)
  default     = []
}

variable "autoscale_enabled" {
  description = "Create CPU-based autoscale rules for the scale set."
  type        = bool
  default     = false
}

variable "autoscale_min_instances" {
  description = "Minimum instance count when autoscale is enabled."
  type        = number
  default     = 2
}

variable "autoscale_max_instances" {
  description = "Maximum instance count when autoscale is enabled."
  type        = number
  default     = 6
}

variable "autoscale_out_cpu_threshold" {
  description = "Average CPU percentage above which the scale set adds an instance."
  type        = number
  default     = 75
}

variable "autoscale_in_cpu_threshold" {
  description = "Average CPU percentage below which the scale set removes an instance. Keep a wide gap from the scale-out threshold to avoid flapping."
  type        = number
  default     = 25
}
