# Azure AI Services / Azure OpenAI account with model deployments.
#
# Uses azurerm_cognitive_account with a `kind` of AIServices or OpenAI. Note that the
# provider's azurerm_ai_services resource is deprecated and feature-frozen --
# azurerm_cognitive_account is the supported path for both kinds, which is why this
# module has one resource rather than two.
#
# Two operational notes before your first apply:
#   1. custom_subdomain_name is required for Entra ID token auth and for private
#      endpoints. It defaults to the account name here, and it is globally unique.
#   2. Deployment `capacity` is quota-bound per region per subscription. A deployment
#      that plans cleanly can still fail at apply with an insufficient quota error;
#      raise quota in the portal or lower capacity. Model availability also varies by
#      region, so check before picking one.

locals {
  custom_subdomain = coalesce(var.custom_subdomain_name, var.name)

  network_acls_required = (
    var.network_acls_default_action == "Deny" ||
    length(var.allowed_ip_rules) > 0 ||
    length(var.allowed_subnet_ids) > 0
  )

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null
}

resource "azurerm_cognitive_account" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  kind                = var.kind
  sku_name            = var.sku_name

  custom_subdomain_name              = local.custom_subdomain
  local_auth_enabled                 = var.local_authentication_enabled
  public_network_access_enabled      = var.public_network_access_enabled
  outbound_network_access_restricted = var.outbound_network_access_restricted

  dynamic "network_acls" {
    for_each = local.network_acls_required ? [1] : []

    content {
      default_action = var.network_acls_default_action
      ip_rules       = var.allowed_ip_rules

      dynamic "virtual_network_rules" {
        for_each = var.allowed_subnet_ids

        content {
          subnet_id = virtual_network_rules.value
        }
      }
    }
  }

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  tags = var.tags
}

resource "azurerm_cognitive_deployment" "this" {
  for_each = var.deployments

  name                       = each.key
  cognitive_account_id       = azurerm_cognitive_account.this.id
  version_upgrade_option     = each.value.version_upgrade_option
  rai_policy_name            = each.value.rai_policy_name
  dynamic_throttling_enabled = each.value.dynamic_throttling_enabled

  model {
    format  = each.value.model_format
    name    = each.value.model_name
    version = each.value.model_version
  }

  sku {
    name     = each.value.sku_name
    capacity = each.value.capacity
  }
}

resource "azurerm_role_assignment" "this" {
  for_each = var.role_assignments

  scope                            = azurerm_cognitive_account.this.id
  role_definition_name             = each.value.role_definition_name
  principal_id                     = each.value.principal_id
  principal_type                   = each.value.principal_type
  skip_service_principal_aad_check = true
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_cognitive_account.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "Audit"
  }

  enabled_log {
    category = "RequestResponse"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
