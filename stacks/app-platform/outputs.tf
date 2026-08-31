output "app_service_url" {
  description = "HTTPS URL of the web app, or null when App Service is disabled."
  value       = try(module.app_service[0].url, null)
}

output "app_service_identity_principal_id" {
  description = "Principal ID of the web app identity, or null."
  value       = try(module.app_service[0].identity_principal_id, null)
}

output "app_service_staging_hostname" {
  description = "Staging slot hostname, or null when the slot is disabled."
  value       = try(module.app_service[0].staging_slot_hostname, null)
}

output "container_app_fqdns" {
  description = "Map of container app name to its ingress FQDN."
  value       = try(module.container_apps[0].app_fqdns, {})
}

output "container_app_identity_principal_ids" {
  description = "Map of container app name to its identity principal ID."
  value       = try(module.container_apps[0].app_identity_principal_ids, {})
}

output "container_apps_environment_id" {
  description = "Container Apps environment ID, or null when disabled."
  value       = try(module.container_apps[0].environment_id, null)
}

output "application_gateway_public_ip" {
  description = "Public IP of the Application Gateway, or null when disabled. Point your DNS records here."
  value       = try(module.application_gateway[0].public_ip_address, null)
}

output "application_gateway_waf_policy_id" {
  description = "WAF policy ID, or null when the gateway or WAF is disabled."
  value       = try(module.application_gateway[0].waf_policy_id, null)
}

output "function_app_url" {
  description = "HTTPS URL of the function app, or null when disabled."
  value       = try(module.function_app[0].url, null)
}

output "function_app_identity_principal_id" {
  description = "Principal ID of the function app identity, or null."
  value       = try(module.function_app[0].identity_principal_id, null)
}
