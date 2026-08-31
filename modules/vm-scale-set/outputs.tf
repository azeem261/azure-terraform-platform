output "id" {
  description = "Scale set resource ID."
  value       = azurerm_linux_virtual_machine_scale_set.this.id
}

output "name" {
  description = "Scale set name."
  value       = azurerm_linux_virtual_machine_scale_set.this.name
}

output "identity_principal_id" {
  description = "Principal ID of the scale set system-assigned identity, or null when it has none."
  value       = try(azurerm_linux_virtual_machine_scale_set.this.identity[0].principal_id, null)
}

output "unique_id" {
  description = "Azure-generated unique ID of the scale set."
  value       = azurerm_linux_virtual_machine_scale_set.this.unique_id
}

output "autoscale_setting_id" {
  description = "Autoscale setting resource ID, or null when autoscale is disabled."
  value       = try(azurerm_monitor_autoscale_setting.this[0].id, null)
}
