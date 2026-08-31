output "environment_id" {
  description = "Container Apps environment resource ID."
  value       = azurerm_container_app_environment.this.id
}

output "environment_name" {
  description = "Container Apps environment name."
  value       = azurerm_container_app_environment.this.name
}

output "environment_default_domain" {
  description = "Default domain suffix apps in this environment are published under."
  value       = azurerm_container_app_environment.this.default_domain
}

output "environment_static_ip_address" {
  description = "Static inbound IP of the environment. Private when internal_load_balancer_enabled is true."
  value       = azurerm_container_app_environment.this.static_ip_address
}

output "app_fqdns" {
  description = "Map of app name to its ingress FQDN, for apps that have ingress enabled."
  value       = { for name, app in azurerm_container_app.this : name => try(app.ingress[0].fqdn, null) }
}

output "app_ids" {
  description = "Map of app name to resource ID."
  value       = { for name, app in azurerm_container_app.this : name => app.id }
}

output "app_identity_principal_ids" {
  description = "Map of app name to the principal ID of its system-assigned identity. Grant these access to ACR, Key Vault and databases."
  value       = { for name, app in azurerm_container_app.this : name => try(app.identity[0].principal_id, null) }
}
