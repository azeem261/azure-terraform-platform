output "id" {
  description = "Search service resource ID."
  value       = azurerm_search_service.this.id
}

output "name" {
  description = "Search service name."
  value       = azurerm_search_service.this.name
}

output "endpoint" {
  description = "Search service endpoint URL, e.g. https://srch-payments-dev-weu.search.windows.net."
  value       = "https://${azurerm_search_service.this.name}.search.windows.net"
}

output "primary_key" {
  description = "Primary admin key. Sensitive, and unusable when local authentication is disabled."
  value       = azurerm_search_service.this.primary_key
  sensitive   = true
}

output "query_keys" {
  description = "Read-only query keys. Sensitive. Use these in clients rather than the admin key."
  value       = azurerm_search_service.this.query_keys
  sensitive   = true
}

output "identity_principal_id" {
  description = "Principal ID of the service system-assigned identity, or null. Grant this Storage Blob Data Reader so indexers can pull documents without keys."
  value       = try(azurerm_search_service.this.identity[0].principal_id, null)
}
