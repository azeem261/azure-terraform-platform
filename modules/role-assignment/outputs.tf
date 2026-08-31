output "ids" {
  description = "Map of logical assignment key to the role assignment resource ID."
  value       = { for key, assignment in azurerm_role_assignment.this : key => assignment.id }
}

output "principal_ids" {
  description = "Map of logical assignment key to the principal that was granted the role."
  value       = { for key, assignment in azurerm_role_assignment.this : key => assignment.principal_id }
}
