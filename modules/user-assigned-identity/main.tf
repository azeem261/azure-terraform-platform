# User-assigned managed identity, its role grants, and any federated credentials.
#
# Federated credentials are what make an identity usable without secrets: AKS
# workload identity and GitHub/Azure DevOps OIDC all work by federating an external
# token issuer to this identity. Get the subject string wrong and the token exchange
# fails with a generic AADSTS70021 -- there is no partial match, it is exact.

resource "azurerm_user_assigned_identity" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  tags = var.tags
}

resource "azurerm_role_assignment" "this" {
  for_each = var.role_assignments

  scope                = each.value.scope
  role_definition_name = each.value.role_definition_name
  principal_id         = azurerm_user_assigned_identity.this.principal_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_federated_identity_credential" "this" {
  for_each = var.federated_credentials

  name                = each.key
  resource_group_name = var.resource_group_name
  parent_id           = azurerm_user_assigned_identity.this.id
  issuer              = each.value.issuer
  subject             = each.value.subject
  audience            = each.value.audience
}
