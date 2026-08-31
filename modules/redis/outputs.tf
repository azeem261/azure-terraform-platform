output "id" {
  description = "Redis cache resource ID."
  value       = azurerm_redis_cache.this.id
}

output "name" {
  description = "Cache name."
  value       = azurerm_redis_cache.this.name
}

output "hostname" {
  description = "Cache hostname. Connect on the SSL port with TLS."
  value       = azurerm_redis_cache.this.hostname
}

output "ssl_port" {
  description = "TLS port, normally 6380."
  value       = azurerm_redis_cache.this.ssl_port
}

output "primary_access_key" {
  description = "Primary access key. Sensitive, and unusable when access_keys_authentication_enabled is false."
  value       = azurerm_redis_cache.this.primary_access_key
  sensitive   = true
}

output "primary_connection_string" {
  description = "Primary connection string. Sensitive. Prefer Entra ID authentication where the client library supports it."
  value       = azurerm_redis_cache.this.primary_connection_string
  sensitive   = true
}

output "identity_principal_id" {
  description = "Principal ID of the cache system-assigned identity, or null."
  value       = try(azurerm_redis_cache.this.identity[0].principal_id, null)
}
