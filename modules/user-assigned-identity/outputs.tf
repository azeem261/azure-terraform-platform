output "id" {
  description = "Resource ID of the managed identity. Pass this to identity_ids on any resource."
  value       = azurerm_user_assigned_identity.this.id
}

output "name" {
  description = "Identity name."
  value       = azurerm_user_assigned_identity.this.name
}

output "principal_id" {
  description = "Object ID of the identity's service principal. Use this as principal_id in role assignments."
  value       = azurerm_user_assigned_identity.this.principal_id
}

output "client_id" {
  description = "Application (client) ID. Workloads use this to request tokens, e.g. the azure.workload.identity/client-id pod annotation."
  value       = azurerm_user_assigned_identity.this.client_id
}

output "tenant_id" {
  description = "Tenant the identity belongs to."
  value       = azurerm_user_assigned_identity.this.tenant_id
}
