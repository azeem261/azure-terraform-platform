output "id" {
  description = "Virtual network resource ID."
  value       = azurerm_virtual_network.this.id
}

output "name" {
  description = "Virtual network name."
  value       = azurerm_virtual_network.this.name
}

output "address_space" {
  description = "VNet address space."
  value       = azurerm_virtual_network.this.address_space
}

output "subnet_ids" {
  description = "Map of subnet logical key to subnet resource ID, e.g. subnet_ids[\"aks\"]."
  value       = { for key, subnet in azurerm_subnet.this : key => subnet.id }
}

output "subnet_names" {
  description = "Map of subnet logical key to the actual Azure subnet name."
  value       = { for key, subnet in azurerm_subnet.this : key => subnet.name }
}

output "subnet_address_prefixes" {
  description = "Map of subnet logical key to its address prefixes."
  value       = { for key, subnet in azurerm_subnet.this : key => subnet.address_prefixes }
}

output "network_security_group_ids" {
  description = "Map of subnet logical key to the ID of its dedicated NSG, for the subnets that have one."
  value       = { for key, nsg in azurerm_network_security_group.this : key => nsg.id }
}
