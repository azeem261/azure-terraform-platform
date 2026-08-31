variable "name" {
  description = "NAT gateway name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the gateway and its public IPs in."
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

variable "zones" {
  description = "Availability zones for the gateway, e.g. [\"1\"]. A NAT gateway is zonal, not zone-redundant: to survive a zone failure you deploy one per zone and attach each to that zone's subnets. Leave empty for no zone (regional) placement."
  type        = list(string)
  default     = []
}

variable "idle_timeout_in_minutes" {
  description = "TCP idle timeout, 4 to 120 minutes. Raise it if long-lived outbound connections are being dropped."
  type        = number
  default     = 4
}

variable "public_ip_count" {
  description = "Number of public IPs to allocate. Each IP provides 64,512 SNAT ports; add IPs if you see SNAT port exhaustion on a chatty workload."
  type        = number
  default     = 1

  validation {
    condition     = var.public_ip_count >= 1 && var.public_ip_count <= 16
    error_message = "public_ip_count must be between 1 and 16."
  }
}

variable "public_ip_prefix_length" {
  description = "Allocate a contiguous public IP prefix instead of individual IPs, e.g. 30 for a /30 (4 addresses). Useful when a downstream partner must allow-list your egress range. Leave null to use individual IPs."
  type        = number
  default     = null
}
