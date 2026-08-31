output "id" {
  description = "Key Vault resource ID."
  value       = azurerm_key_vault.this.id
}

output "name" {
  description = "Key Vault name."
  value       = azurerm_key_vault.this.name
}

output "vault_uri" {
  description = "Key Vault data-plane URI, e.g. https://kv-payments-dev-weu.vault.azure.net/."
  value       = azurerm_key_vault.this.vault_uri
}

output "tenant_id" {
  description = "Tenant the vault is bound to."
  value       = azurerm_key_vault.this.tenant_id
}

output "secret_ids" {
  description = "Map of seeded secret name to its versionless Key Vault secret ID."
  value       = { for name, secret in azurerm_key_vault_secret.this : name => secret.versionless_id }
}
