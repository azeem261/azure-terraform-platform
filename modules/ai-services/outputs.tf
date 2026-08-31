output "id" {
  description = "Cognitive account resource ID. Pass this as ai_services_id when wiring a Foundry hub connection."
  value       = azurerm_cognitive_account.this.id
}

output "name" {
  description = "Account name."
  value       = azurerm_cognitive_account.this.name
}

output "endpoint" {
  description = "Account endpoint URL. This is the base URL your SDK client is configured with."
  value       = azurerm_cognitive_account.this.endpoint
}

output "primary_access_key" {
  description = "Primary API key. Sensitive, and unusable when local_authentication_enabled is false. Prefer Entra ID tokens."
  value       = azurerm_cognitive_account.this.primary_access_key
  sensitive   = true
}

output "identity_principal_id" {
  description = "Principal ID of the account system-assigned identity, or null. Grant this access to storage and AI Search for on-your-data scenarios."
  value       = try(azurerm_cognitive_account.this.identity[0].principal_id, null)
}

output "deployment_names" {
  description = "Names of the model deployments created. Pass one of these as the deployment or model parameter in your API calls."
  value       = keys(azurerm_cognitive_deployment.this)
}

output "deployment_ids" {
  description = "Map of deployment name to resource ID."
  value       = { for name, deployment in azurerm_cognitive_deployment.this : name => deployment.id }
}
