variable "name" {
  description = "Bastion host name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the bastion host and its public IP in."
  type        = string
}

variable "location" {
  description = "Azure region. Must match the VNet region."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "subnet_id" {
  description = "ID of the subnet named exactly AzureBastionSubnet, sized /26 or larger. Azure rejects any other name, and the subnet must not have a route table forcing egress through a firewall unless you have configured that deliberately."
  type        = string
}

variable "sku" {
  description = "Bastion SKU: Developer, Basic, Standard, or Premium. Native client tunneling, IP-based connection and scale units all require Standard or above."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Developer", "Basic", "Standard", "Premium"], var.sku)
    error_message = "sku must be Developer, Basic, Standard, or Premium."
  }
}

variable "scale_units" {
  description = "Number of scale units, 2 to 50. Each unit adds concurrent session capacity. Standard SKU or above only."
  type        = number
  default     = 2
}

variable "copy_paste_enabled" {
  description = "Allow copy and paste through the browser session."
  type        = bool
  default     = true
}

variable "file_copy_enabled" {
  description = "Allow file transfer through the session. Standard SKU or above."
  type        = bool
  default     = false
}

variable "tunneling_enabled" {
  description = "Allow native client tunneling (az network bastion ssh / rdp, and port forwarding). Standard SKU or above. This is what lets you use your own SSH client instead of the portal."
  type        = bool
  default     = true
}

variable "ip_connect_enabled" {
  description = "Allow connecting to a private IP directly rather than selecting a VM resource. Standard SKU or above."
  type        = bool
  default     = false
}

variable "shareable_link_enabled" {
  description = "Allow generating shareable links to VMs. Standard SKU or above. Leave off unless you have a specific need, since links widen the access surface."
  type        = bool
  default     = false
}

variable "session_recording_enabled" {
  description = "Record sessions for audit. Premium SKU only."
  type        = bool
  default     = false
}

variable "zones" {
  description = "Availability zones for the bastion public IP, e.g. [\"1\", \"2\", \"3\"]. Leave empty for no zone pinning."
  type        = list(string)
  default     = []
}
