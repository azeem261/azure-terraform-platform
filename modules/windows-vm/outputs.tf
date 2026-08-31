output "id" {
  description = "Virtual machine resource ID."
  value       = azurerm_windows_virtual_machine.this.id
}

output "name" {
  description = "Virtual machine name."
  value       = azurerm_windows_virtual_machine.this.name
}

output "private_ip_address" {
  description = "Primary private IP address of the VM."
  value       = azurerm_windows_virtual_machine.this.private_ip_address
}

output "public_ip_address" {
  description = "Public IP address, or null when public_ip_enabled is false."
  value       = try(azurerm_public_ip.this[0].ip_address, null)
}

output "network_interface_id" {
  description = "Primary NIC resource ID."
  value       = azurerm_network_interface.this.id
}

output "identity_principal_id" {
  description = "Principal ID of the VM system-assigned identity, or null when it has none."
  value       = try(azurerm_windows_virtual_machine.this.identity[0].principal_id, null)
}

output "admin_username" {
  description = "Local administrator account name."
  value       = azurerm_windows_virtual_machine.this.admin_username
}

output "admin_password" {
  description = "Administrator password. Sensitive; retrieve with terraform output -raw admin_password."
  value       = local.admin_password
  sensitive   = true
}

output "admin_password_secret_id" {
  description = "Key Vault secret ID holding the generated password, or null when not stored in a vault."
  value       = try(azurerm_key_vault_secret.admin_password[0].versionless_id, null)
}
