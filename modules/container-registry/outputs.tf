output "id" {
  description = "Registry resource ID. Pass this to attached_acr_ids on the AKS module."
  value       = azurerm_container_registry.this.id
}

output "name" {
  description = "Registry name."
  value       = azurerm_container_registry.this.name
}

output "login_server" {
  description = "Registry login server hostname, e.g. crpaymentsdevweu.azurecr.io. Use this as the image prefix."
  value       = azurerm_container_registry.this.login_server
}

output "identity_principal_id" {
  description = "Principal ID of the registry system-assigned identity, or null when it has none."
  value       = try(azurerm_container_registry.this.identity[0].principal_id, null)
}

output "admin_username" {
  description = "Admin username, or null when admin_enabled is false."
  value       = var.admin_enabled ? azurerm_container_registry.this.admin_username : null
}

output "admin_password" {
  description = "Admin password, or null when admin_enabled is false. Sensitive."
  value       = var.admin_enabled ? azurerm_container_registry.this.admin_password : null
  sensitive   = true
}
