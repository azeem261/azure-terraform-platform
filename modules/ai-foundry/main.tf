# Azure AI Foundry hub and projects.
#
# A Foundry hub is the shared workspace: it owns the storage, key vault, registry and
# App Insights that projects inherit, plus networking and shared connections.
# Projects under it are the unit of team isolation.
#
# The dependency role assignments below are the part people miss. A hub will provision
# happily without them and then fail the first time anyone opens a project, because
# its identity cannot read the storage account it was told to use. Keep
# grant_hub_identity_dependency_access on unless you are granting those elsewhere.

locals {
  identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null

  managed_network_enabled = var.managed_network_isolation_mode != "Disabled"

  grant_dependencies = var.grant_hub_identity_dependency_access
  hub_principal_id   = try(azurerm_ai_foundry.this.identity[0].principal_id, null)

  # Only grant where the dependency actually exists.
  dependency_scopes = merge(
    {
      storage_blob = {
        scope = var.storage_account_id
        role  = "Storage Blob Data Contributor"
      }
      storage_file = {
        scope = var.storage_account_id
        role  = "Storage File Data Privileged Contributor"
      }
      key_vault = {
        scope = var.key_vault_id
        role  = "Key Vault Administrator"
      }
    },
    var.container_registry_id == null ? {} : {
      registry = {
        scope = var.container_registry_id
        role  = "AcrPull"
      }
    }
  )
}

resource "azurerm_ai_foundry" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  friendly_name = coalesce(var.friendly_name, var.name)
  description   = var.description

  key_vault_id            = var.key_vault_id
  storage_account_id      = var.storage_account_id
  container_registry_id   = var.container_registry_id
  application_insights_id = var.application_insights_id

  public_network_access          = var.public_network_access
  high_business_impact_enabled   = var.high_business_impact_enabled
  primary_user_assigned_identity = var.primary_user_assigned_identity

  identity {
    type         = var.identity_type
    identity_ids = local.identity_ids
  }

  dynamic "managed_network" {
    for_each = local.managed_network_enabled ? [1] : []

    content {
      isolation_mode = var.managed_network_isolation_mode
    }
  }

  tags = var.tags
}

resource "azurerm_ai_foundry_project" "this" {
  for_each = var.projects

  name               = each.key
  location           = azurerm_ai_foundry.this.location
  ai_services_hub_id = azurerm_ai_foundry.this.id

  friendly_name = coalesce(each.value.friendly_name, each.key)
  description   = each.value.description

  high_business_impact_enabled = each.value.high_business_impact_enabled

  identity {
    type         = each.value.identity_type
    identity_ids = length(each.value.identity_ids) > 0 ? each.value.identity_ids : null
  }

  tags = var.tags
}

# Grants the hub identity needs on its own dependencies.
resource "azurerm_role_assignment" "hub_dependencies" {
  for_each = local.grant_dependencies && local.hub_principal_id != null ? local.dependency_scopes : {}

  scope                            = each.value.scope
  role_definition_name             = each.value.role
  principal_id                     = local.hub_principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

# Grants for humans and pipelines on the hub itself.
resource "azurerm_role_assignment" "hub" {
  for_each = var.hub_role_assignments

  scope                = azurerm_ai_foundry.this.id
  role_definition_name = each.value.role_definition_name
  principal_id         = each.value.principal_id
  principal_type       = each.value.principal_type
}
