variable "name" {
  description = "Virtual network name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the network in."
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

variable "address_space" {
  description = "VNet address space in CIDR notation, e.g. [\"10.10.0.0/16\"]."
  type        = list(string)
}

variable "dns_servers" {
  description = "Custom DNS servers for the VNet. Leave empty to use Azure-provided DNS."
  type        = list(string)
  default     = []
}

variable "subnets" {
  description = <<-DESC
    Subnets to create, keyed by a logical name used for outputs and cross-references.
    The key is the logical handle; `name` overrides the actual Azure subnet name,
    which is required for fixed-name subnets such as AzureBastionSubnet or GatewaySubnet.

    Leave create_network_security_group at its default of true to get a dedicated NSG
    per subnet, populated from `security_rules` and associated automatically. Azure's
    own default rules already deny inbound internet traffic, so `security_rules` only
    needs to carry the exceptions you intend to allow.
  DESC
  type = map(object({
    name             = optional(string)
    address_prefixes = list(string)

    service_endpoints                 = optional(list(string), [])
    private_endpoint_network_policies = optional(string, "Enabled")
    default_outbound_access_enabled   = optional(bool, false)

    create_network_security_group = optional(bool, true)
    security_rules = optional(list(object({
      name                         = string
      priority                     = number
      direction                    = string
      access                       = string
      protocol                     = string
      description                  = optional(string)
      source_port_range            = optional(string)
      source_port_ranges           = optional(list(string))
      destination_port_range       = optional(string)
      destination_port_ranges      = optional(list(string))
      source_address_prefix        = optional(string)
      source_address_prefixes      = optional(list(string))
      destination_address_prefix   = optional(string)
      destination_address_prefixes = optional(list(string))
    })), [])

    delegation = optional(object({
      service_name = string
      actions      = optional(list(string))
    }))

    route_table_id = optional(string)
    nat_gateway_id = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for key, subnet in var.subnets :
      contains(["Enabled", "Disabled", "NetworkSecurityGroupEnabled", "RouteTableEnabled"], subnet.private_endpoint_network_policies)
    ])
    error_message = "private_endpoint_network_policies must be Enabled, Disabled, NetworkSecurityGroupEnabled, or RouteTableEnabled."
  }
}

variable "peerings" {
  description = "VNet peerings created from this VNet outward, keyed by logical name. The reverse peering must be created separately from the remote VNet."
  type = map(object({
    remote_virtual_network_id    = string
    allow_virtual_network_access = optional(bool, true)
    allow_forwarded_traffic      = optional(bool, false)
    allow_gateway_transit        = optional(bool, false)
    use_remote_gateways          = optional(bool, false)
  }))
  default = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream VNet and NSG diagnostics to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
