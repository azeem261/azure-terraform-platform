output "zone_ids" {
  description = "Map of zone name to zone resource ID. Feed the relevant entry into a private endpoint's private_dns_zone_ids."
  value       = { for name, zone in azurerm_private_dns_zone.this : name => zone.id }
}

output "zone_names" {
  description = "Names of the zones created by this module."
  value       = keys(azurerm_private_dns_zone.this)
}

output "well_known_zones" {
  description = "Lookup of friendly service handle to the official Azure privatelink zone name, e.g. well_known_zones[\"blob\"]. Available even when `zones` is empty, so you can use this module purely as a reference table."
  value       = local.well_known_zones
}
