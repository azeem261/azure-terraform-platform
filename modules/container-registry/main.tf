# Azure Container Registry.
#
# Premium-only features are gated behind a local rather than left to fail at apply,
# because the API errors ("not supported for the SKU") do not say which setting is at
# fault. Set sku = "Premium" and the firewall, geo-replication, retention and trust
# settings start taking effect; on Basic or Standard they are quietly skipped.

locals {
  premium = var.sku == "Premium"

  network_rules_required = local.premium && (
    var.network_rule_default_action == "Deny" || length(var.allowed_ip_rules) > 0
  )

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null
}

resource "azurerm_container_registry" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku

  admin_enabled                 = var.admin_enabled
  public_network_access_enabled = var.public_network_access_enabled
  network_rule_bypass_option    = var.network_rule_bypass_option

  zone_redundancy_enabled = local.premium ? var.zone_redundancy_enabled : null
  anonymous_pull_enabled  = var.sku == "Basic" ? false : var.anonymous_pull_enabled
  data_endpoint_enabled   = local.premium ? var.data_endpoint_enabled : null

  retention_policy_in_days  = local.premium && var.retention_policy_days > 0 ? var.retention_policy_days : null
  trust_policy_enabled      = local.premium ? var.trust_policy_enabled : null
  quarantine_policy_enabled = local.premium ? var.quarantine_policy_enabled : null

  dynamic "georeplications" {
    for_each = local.premium ? var.georeplications : {}

    content {
      location                  = georeplications.key
      zone_redundancy_enabled   = georeplications.value.zone_redundancy_enabled
      regional_endpoint_enabled = georeplications.value.regional_endpoint_enabled
      tags                      = var.tags
    }
  }

  # network_rule_set is a typed attribute in azurerm 4.x, not a nested block, so it
  # is assigned a list of objects rather than declared with a dynamic block.
  network_rule_set = local.network_rules_required ? [{
    default_action = var.network_rule_default_action
    ip_rule = [
      for cidr in var.allowed_ip_rules : {
        action   = "Allow"
        ip_range = cidr
      }
    ]
  }] : []

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  tags = var.tags
}

resource "azurerm_role_assignment" "this" {
  for_each = var.role_assignments

  scope                            = azurerm_container_registry.this.id
  role_definition_name             = each.value.role_definition_name
  principal_id                     = each.value.principal_id
  principal_type                   = each.value.principal_type
  skip_service_principal_aad_check = true
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_container_registry.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "ContainerRegistryRepositoryEvents"
  }

  enabled_log {
    category = "ContainerRegistryLoginEvents"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
