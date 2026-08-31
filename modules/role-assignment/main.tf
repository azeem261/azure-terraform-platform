# Bulk role assignments driven by a single map.
#
# Use this for the cross-cutting grants a stack needs -- AKS to ACR, an app identity
# to Key Vault, a platform group to a resource group -- so all RBAC for the stack is
# declared in one readable place instead of scattered across modules.

resource "azurerm_role_assignment" "this" {
  for_each = var.assignments

  scope                = each.value.scope
  principal_id         = each.value.principal_id
  role_definition_name = each.value.role_definition_name
  role_definition_id   = each.value.role_definition_id
  principal_type       = each.value.principal_type
  description          = each.value.description
  condition            = each.value.condition
  condition_version    = each.value.condition_version

  skip_service_principal_aad_check = each.value.skip_service_principal_aad_check
}
