output "id" {
  description = "Virtual machine resource ID."
  value       = azurerm_linux_virtual_machine.this.id
}

output "name" {
  description = "Virtual machine name."
  value       = azurerm_linux_virtual_machine.this.name
}

output "private_ip_address" {
  description = "Primary private IP address of the VM."
  value       = azurerm_linux_virtual_machine.this.private_ip_address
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
  description = "Principal ID of the VM system-assigned identity, or null when it has none. Use this in role assignments."
  value       = try(azurerm_linux_virtual_machine.this.identity[0].principal_id, null)
}

output "admin_username" {
  description = "Admin username configured on the VM."
  value       = azurerm_linux_virtual_machine.this.admin_username
}

output "ssh_private_key_pem" {
  description = "PEM private key when the module generated the key pair, otherwise null. Sensitive -- retrieve with: terraform output -raw ssh_private_key_pem."
  value       = try(tls_private_key.generated[0].private_key_pem, null)
  sensitive   = true
}

output "ssh_public_key_openssh" {
  description = "The public key configured on the VM, whether supplied or generated."
  value       = local.ssh_public_key
}

output "ssh_private_key_secret_id" {
  description = "Key Vault secret ID holding the generated private key, or null when not stored in a vault."
  value       = try(azurerm_key_vault_secret.ssh_private_key[0].versionless_id, null)
}
