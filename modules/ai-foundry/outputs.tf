output "hub_id" {
  description = "AI Foundry hub resource ID."
  value       = azurerm_ai_foundry.this.id
}

output "hub_name" {
  description = "AI Foundry hub name."
  value       = azurerm_ai_foundry.this.name
}

output "hub_workspace_id" {
  description = "Immutable workspace GUID of the hub."
  value       = azurerm_ai_foundry.this.workspace_id
}

output "hub_discovery_url" {
  description = "Discovery URL used by the SDK and CLI to resolve hub endpoints."
  value       = azurerm_ai_foundry.this.discovery_url
}

output "hub_identity_principal_id" {
  description = "Principal ID of the hub identity. Grant this access to any data source projects need to read."
  value       = try(azurerm_ai_foundry.this.identity[0].principal_id, null)
}

output "project_ids" {
  description = "Map of project name to resource ID."
  value       = { for name, project in azurerm_ai_foundry_project.this : name => project.id }
}

output "project_guids" {
  description = "Map of project name to its immutable project GUID."
  value       = { for name, project in azurerm_ai_foundry_project.this : name => project.project_id }
}

output "project_identity_principal_ids" {
  description = "Map of project name to the principal ID of its identity. Each project has its own identity, so data access must be granted per project."
  value       = { for name, project in azurerm_ai_foundry_project.this : name => try(project.identity[0].principal_id, null) }
}
