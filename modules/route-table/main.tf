# Route table for forced tunnelling and egress control.
#
# `route` is a typed set attribute in azurerm 4.x, not a nested block, so it is
# assigned rather than declared with `dynamic`.
#
# Attach the resulting ID to a subnet via the virtual-network module's
# subnets[*].route_table_id.

resource "azurerm_route_table" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  bgp_route_propagation_enabled = var.bgp_route_propagation_enabled

  route = [
    for name, route in var.routes : {
      name           = name
      address_prefix = route.address_prefix
      next_hop_type  = route.next_hop_type
      # Azure rejects this field for every hop type except VirtualAppliance.
      next_hop_in_ip_address = route.next_hop_type == "VirtualAppliance" ? route.next_hop_ip_address : null
    }
  ]

  tags = var.tags
}
