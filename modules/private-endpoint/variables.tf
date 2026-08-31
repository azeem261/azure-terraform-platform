variable "name" {
  description = "Private endpoint name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the private endpoint in."
  type        = string
}

variable "location" {
  description = "Azure region. Must match the region of the subnet."
  type        = string
}

variable "tags" {
  description = "Tags applied to the private endpoint."
  type        = map(string)
  default     = {}
}

variable "subnet_id" {
  description = "Subnet hosting the private endpoint NIC. The subnet must allow private endpoints (private_endpoint_network_policies is often set to Disabled for these)."
  type        = string
}

variable "private_connection_resource_id" {
  description = "Resource ID of the Azure service to connect to privately, e.g. a storage account or Key Vault ID."
  type        = string
}

variable "subresource_names" {
  description = "Target sub-resources on the service, e.g. [\"blob\"] for storage, [\"vault\"] for Key Vault, [\"sqlServer\"] for SQL, [\"management\"] for AKS. See docs/private-endpoints.md for the full lookup."
  type        = list(string)
}

variable "private_dns_zone_ids" {
  description = "Private DNS zone IDs to register the endpoint's A record in. Leave empty to manage DNS yourself."
  type        = list(string)
  default     = []
}

variable "is_manual_connection" {
  description = "Require the service owner to approve the connection. Only needed when connecting across tenants or subscriptions you do not control."
  type        = bool
  default     = false
}

variable "request_message" {
  description = "Message shown to the service owner when is_manual_connection is true. Max 140 characters."
  type        = string
  default     = null
}

variable "custom_network_interface_name" {
  description = "Explicit name for the generated NIC. Leave null to let Azure name it."
  type        = string
  default     = null
}
