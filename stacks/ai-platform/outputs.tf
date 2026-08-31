output "ai_services_endpoint" {
  description = "AI Services endpoint URL, or null when disabled. Configure your SDK client with this."
  value       = try(module.ai_services[0].endpoint, null)
}

output "ai_services_id" {
  description = "AI Services account resource ID, or null when disabled."
  value       = try(module.ai_services[0].id, null)
}

output "ai_services_identity_principal_id" {
  description = "Principal ID of the AI Services identity, or null."
  value       = try(module.ai_services[0].identity_principal_id, null)
}

output "model_deployment_names" {
  description = "Deployment names available on the account. Pass one of these as the deployment parameter."
  value       = try(module.ai_services[0].deployment_names, [])
}

output "search_endpoint" {
  description = "AI Search endpoint URL, or null when disabled."
  value       = try(module.search[0].endpoint, null)
}

output "search_id" {
  description = "AI Search service resource ID, or null when disabled."
  value       = try(module.search[0].id, null)
}

output "search_identity_principal_id" {
  description = "Principal ID of the search service identity, or null."
  value       = try(module.search[0].identity_principal_id, null)
}

output "foundry_hub_id" {
  description = "AI Foundry hub resource ID, or null when the hub is disabled."
  value       = try(module.foundry[0].hub_id, null)
}

output "foundry_hub_name" {
  description = "AI Foundry hub name, or null when disabled."
  value       = try(module.foundry[0].hub_name, null)
}

output "foundry_project_ids" {
  description = "Map of Foundry project name to resource ID."
  value       = try(module.foundry[0].project_ids, {})
}

output "foundry_project_identity_principal_ids" {
  description = "Map of Foundry project name to its identity principal ID. Grant these access to any data source the project reads."
  value       = try(module.foundry[0].project_identity_principal_ids, {})
}
