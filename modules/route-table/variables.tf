variable "name" {
  description = "Route table name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the route table in."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tags" {
  description = "Tags applied to the route table."
  type        = map(string)
  default     = {}
}

variable "bgp_route_propagation_enabled" {
  description = "Allow routes learned via BGP (from ExpressRoute or a VPN gateway) to propagate into this table. Set false on a spoke whose egress must go through a firewall, or the on-premises routes will bypass it."
  type        = bool
  default     = true
}

variable "routes" {
  description = <<-DESC
    Routes keyed by route name.

    next_hop_type is one of: VirtualAppliance (a firewall or NVA -- the only one that
    needs next_hop_ip_address), VirtualNetworkGateway, VnetLocal, Internet, or None.

    The common egress-control pattern is a single default route to a firewall:

      routes = {
        default = {
          address_prefix         = "0.0.0.0/0"
          next_hop_type          = "VirtualAppliance"
          next_hop_ip_address    = "10.0.1.4"
        }
      }

    Beware: applying that to a subnet holding an AKS cluster requires
    outbound_type = "userDefinedRouting" on the cluster, and the firewall must already
    allow the AKS required egress FQDNs, or nodes never reach Ready.
  DESC
  type = map(object({
    address_prefix      = string
    next_hop_type       = string
    next_hop_ip_address = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for name, route in var.routes :
      contains(["VirtualAppliance", "VirtualNetworkGateway", "VnetLocal", "Internet", "None"], route.next_hop_type)
    ])
    error_message = "next_hop_type must be VirtualAppliance, VirtualNetworkGateway, VnetLocal, Internet, or None."
  }

  validation {
    condition = alltrue([
      for name, route in var.routes :
      route.next_hop_type != "VirtualAppliance" || route.next_hop_ip_address != null
    ])
    error_message = "next_hop_ip_address is required when next_hop_type is VirtualAppliance."
  }
}
