# Azure AI Search service.
#
# The two settings people get wrong: sku cannot be changed after creation (you rebuild
# the service to move up), and partition_count only accepts 1, 2, 3, 4, 6 or 12.
# Replicas buy query throughput and SLA; partitions buy index storage and indexing
# speed. Billing is replicas x partitions in search units, so scale the axis you
# actually need.

locals {
  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null
}

resource "azurerm_search_service" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku

  replica_count   = var.replica_count
  partition_count = var.partition_count

  semantic_search_sku = var.semantic_search_sku

  local_authentication_enabled  = var.local_authentication_enabled
  authentication_failure_mode   = var.local_authentication_enabled ? var.authentication_failure_mode : null
  public_network_access_enabled = var.public_network_access_enabled
  allowed_ips                   = var.allowed_ips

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

  scope                            = azurerm_search_service.this.id
  role_definition_name             = each.value.role_definition_name
  principal_id                     = each.value.principal_id
  principal_type                   = each.value.principal_type
  skip_service_principal_aad_check = true
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_search_service.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "OperationLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
