output "id" {
  description = "Function app resource ID."
  value       = azurerm_linux_function_app.this.id
}

output "name" {
  description = "Function app name."
  value       = azurerm_linux_function_app.this.name
}

output "default_hostname" {
  description = "Default hostname, without a scheme."
  value       = azurerm_linux_function_app.this.default_hostname
}

output "url" {
  description = "Full HTTPS URL of the app."
  value       = "https://${azurerm_linux_function_app.this.default_hostname}"
}

output "service_plan_id" {
  description = "Plan the app runs on, whether created here or supplied."
  value       = local.plan_id
}

output "identity_principal_id" {
  description = "Principal ID of the app identity, or null. Grant this access to storage, Key Vault and any triggers it reads."
  value       = try(azurerm_linux_function_app.this.identity[0].principal_id, null)
}

output "outbound_ip_addresses" {
  description = "Comma-separated outbound IPs. Use these when allow-listing the app downstream."
  value       = azurerm_linux_function_app.this.outbound_ip_addresses
}

output "storage_role_assignments_needed" {
  description = "Roles the app identity needs on the runtime storage account when storage_uses_managed_identity is true. Blob alone is not enough: without Queue and Table, timer and durable triggers fail silently."
  value = var.storage_uses_managed_identity ? [
    "Storage Blob Data Owner",
    "Storage Queue Data Contributor",
    "Storage Table Data Contributor",
  ] : []
}
