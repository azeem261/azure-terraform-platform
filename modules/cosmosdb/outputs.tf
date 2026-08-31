output "id" {
  description = "Cosmos DB account resource ID."
  value       = azurerm_cosmosdb_account.this.id
}

output "name" {
  description = "Account name."
  value       = azurerm_cosmosdb_account.this.name
}

output "endpoint" {
  description = "Account endpoint URL. Configure your SDK client with this."
  value       = azurerm_cosmosdb_account.this.endpoint
}

output "read_endpoints" {
  description = "Read endpoints across all configured regions."
  value       = azurerm_cosmosdb_account.this.read_endpoints
}

output "primary_key" {
  description = "Primary account key. Sensitive, and unusable when local_authentication_disabled is true."
  value       = azurerm_cosmosdb_account.this.primary_key
  sensitive   = true
}

output "primary_readonly_key" {
  description = "Primary read-only account key. Sensitive."
  value       = azurerm_cosmosdb_account.this.primary_readonly_key
  sensitive   = true
}

output "identity_principal_id" {
  description = "Principal ID of the account system-assigned identity, or null."
  value       = try(azurerm_cosmosdb_account.this.identity[0].principal_id, null)
}

output "database_names" {
  description = "Names of the SQL databases created by this module."
  value       = keys(azurerm_cosmosdb_sql_database.this)
}

output "container_names" {
  description = "Keys (database/container) of the containers created by this module."
  value       = keys(azurerm_cosmosdb_sql_container.this)
}
