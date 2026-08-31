output "id" {
  description = "Private endpoint resource ID."
  value       = azurerm_private_endpoint.this.id
}

output "name" {
  description = "Private endpoint name."
  value       = azurerm_private_endpoint.this.name
}

output "private_ip_address" {
  description = "Private IP address assigned to the endpoint NIC."
  value       = azurerm_private_endpoint.this.private_service_connection[0].private_ip_address
}

output "network_interface_id" {
  description = "Resource ID of the NIC Azure generated for this endpoint."
  value       = azurerm_private_endpoint.this.network_interface[0].id
}
