output "id" {
  description = "Storage account resource ID."
  value       = azurerm_storage_account.this.id
}

output "name" {
  description = "Storage account name."
  value       = azurerm_storage_account.this.name
}

output "primary_blob_endpoint" {
  description = "Primary blob service endpoint URL."
  value       = azurerm_storage_account.this.primary_blob_endpoint
}

output "primary_dfs_endpoint" {
  description = "Primary Data Lake (DFS) endpoint URL, relevant when is_hns_enabled is true."
  value       = azurerm_storage_account.this.primary_dfs_endpoint
}

output "primary_access_key" {
  description = "Primary account access key. Sensitive; empty when shared_access_key_enabled is false."
  value       = azurerm_storage_account.this.primary_access_key
  sensitive   = true
}

output "primary_connection_string" {
  description = "Primary connection string. Sensitive. Prefer managed identity over passing this around."
  value       = azurerm_storage_account.this.primary_connection_string
  sensitive   = true
}

output "identity_principal_id" {
  description = "Principal ID of the account's system-assigned identity, or null when it has none."
  value       = try(azurerm_storage_account.this.identity[0].principal_id, null)
}

output "container_names" {
  description = "Names of the blob containers created by this module."
  value       = keys(azurerm_storage_container.this)
}
