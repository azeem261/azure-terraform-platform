output "id" {
  description = "Route table resource ID. Pass this to a subnet's route_table_id."
  value       = azurerm_route_table.this.id
}

output "name" {
  description = "Route table name."
  value       = azurerm_route_table.this.name
}

output "route_names" {
  description = "Names of the routes defined in this table."
  value       = keys(var.routes)
}
