output "id" {
  description = "Log Analytics workspace resource ID. Pass this to any module's log_analytics_workspace_id input."
  value       = azurerm_log_analytics_workspace.this.id
}

output "name" {
  description = "Workspace name."
  value       = azurerm_log_analytics_workspace.this.name
}

output "workspace_id" {
  description = "Workspace GUID (customer ID) used by agent configuration."
  value       = azurerm_log_analytics_workspace.this.workspace_id
}

output "primary_shared_key" {
  description = "Primary shared key for agent enrolment. Sensitive."
  value       = azurerm_log_analytics_workspace.this.primary_shared_key
  sensitive   = true
}

output "application_insights_id" {
  description = "Application Insights component ID, or null when not enabled."
  value       = try(azurerm_application_insights.this[0].id, null)
}

output "application_insights_connection_string" {
  description = "Application Insights connection string, or null when not enabled. Sensitive."
  value       = try(azurerm_application_insights.this[0].connection_string, null)
  sensitive   = true
}

output "application_insights_instrumentation_key" {
  description = "Application Insights instrumentation key, or null when not enabled. Sensitive."
  value       = try(azurerm_application_insights.this[0].instrumentation_key, null)
  sensitive   = true
}
