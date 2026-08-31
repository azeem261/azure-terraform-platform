output "id" {
  description = "Web app resource ID."
  value       = azurerm_linux_web_app.this.id
}

output "name" {
  description = "Web app name."
  value       = azurerm_linux_web_app.this.name
}

output "default_hostname" {
  description = "Default hostname of the app, without a scheme."
  value       = azurerm_linux_web_app.this.default_hostname
}

output "url" {
  description = "Full HTTPS URL of the app."
  value       = "https://${azurerm_linux_web_app.this.default_hostname}"
}

output "service_plan_id" {
  description = "Plan the app runs on, whether created here or supplied."
  value       = local.plan_id
}

output "identity_principal_id" {
  description = "Principal ID of the app system-assigned identity, or null when it has none. Grant this access to Key Vault and databases."
  value       = try(azurerm_linux_web_app.this.identity[0].principal_id, null)
}

output "outbound_ip_addresses" {
  description = "Comma-separated list of possible outbound IPs. Use these when allow-listing the app on a downstream firewall."
  value       = azurerm_linux_web_app.this.outbound_ip_addresses
}

output "staging_slot_hostname" {
  description = "Default hostname of the staging slot, or null when the slot is disabled."
  value       = try(azurerm_linux_web_app_slot.staging[0].default_hostname, null)
}

output "staging_slot_identity_principal_id" {
  description = "Principal ID of the staging slot identity, or null. Slots have their own identity, so it needs its own role assignments."
  value       = try(azurerm_linux_web_app_slot.staging[0].identity[0].principal_id, null)
}
