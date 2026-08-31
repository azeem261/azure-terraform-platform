output "id" {
  description = "Server resource ID."
  value       = azurerm_postgresql_flexible_server.this.id
}

output "name" {
  description = "Server name."
  value       = azurerm_postgresql_flexible_server.this.name
}

output "fqdn" {
  description = "Fully qualified domain name of the server. Use this as the connection host."
  value       = azurerm_postgresql_flexible_server.this.fqdn
}

output "administrator_login" {
  description = "Administrator username, or null when password authentication is disabled."
  value       = var.password_authentication_enabled ? var.administrator_login : null
}

output "administrator_password" {
  description = "Administrator password. Sensitive; retrieve with terraform output -raw administrator_password."
  value       = local.admin_password
  sensitive   = true
}

output "administrator_password_secret_id" {
  description = "Key Vault secret ID holding the generated password, or null when not stored in a vault."
  value       = try(azurerm_key_vault_secret.admin_password[0].versionless_id, null)
}

output "database_names" {
  description = "Names of the databases created by this module."
  value       = keys(azurerm_postgresql_flexible_server_database.this)
}

output "connection_string_template" {
  description = "libpq connection string with the password left as a placeholder, so it is safe to log. Substitute the password from Key Vault or use an Entra ID token."
  value       = "host=${azurerm_postgresql_flexible_server.this.fqdn} port=5432 dbname=<database> user=${var.administrator_login} password=<password> sslmode=require"
}
