# Private DNS zones and their VNet links.
#
# Every zone in `zones` is linked to every VNet in `virtual_network_links`, which is
# the shape you almost always want: one set of privatelink zones in the hub, linked
# to the hub and each spoke. Zone names must match Azure's published privatelink
# names character for character -- use the well_known_zones output rather than
# typing them, because a typo produces a zone that resolves nothing and no error.

locals {
  # Cartesian product of zones x VNets, flattened into a map Terraform can for_each.
  zone_links = {
    for pair in setproduct(var.zones, keys(var.virtual_network_links)) :
    "${pair[0]}|${pair[1]}" => {
      zone_name = pair[0]
      link_key  = pair[1]
    }
  }
}

resource "azurerm_private_dns_zone" "this" {
  for_each = toset(var.zones)

  name                = each.value
  resource_group_name = var.resource_group_name

  tags = var.tags
}

resource "azurerm_private_dns_zone_virtual_network_link" "this" {
  for_each = local.zone_links

  # Link names are scoped to the zone, so the VNet key alone is unique enough.
  name                  = "link-${each.value.link_key}"
  resource_group_name   = var.resource_group_name
  private_dns_zone_name = azurerm_private_dns_zone.this[each.value.zone_name].name
  virtual_network_id    = var.virtual_network_links[each.value.link_key].virtual_network_id
  registration_enabled  = var.virtual_network_links[each.value.link_key].registration_enabled

  tags = var.tags
}
