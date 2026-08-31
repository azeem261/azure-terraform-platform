# Storage account with secure defaults, optional firewall, and data-plane children.
#
# Defaults chosen: TLS 1.2 floor, no anonymous blob access, blob versioning and
# 7-day soft delete on. The firewall stays open by default because closing it also
# closes Terraform's own data-plane path -- container, queue, table and share
# creation all go through the data plane, so a Deny default action from a build
# agent whose egress IP is not allow-listed fails the apply, not the plan.
# Lock it down by setting network_rules_default_action = "Deny" together with
# allowed_ip_rules / allowed_subnet_ids that include your runner.

locals {
  network_rules_required = (
    var.network_rules_default_action == "Deny" ||
    length(var.allowed_ip_rules) > 0 ||
    length(var.allowed_subnet_ids) > 0
  )

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null
}

resource "azurerm_storage_account" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  account_tier             = var.account_tier
  account_replication_type = var.account_replication_type
  account_kind             = var.account_kind
  access_tier              = var.access_tier
  is_hns_enabled           = var.is_hns_enabled

  https_traffic_only_enabled      = true
  min_tls_version                 = var.min_tls_version
  shared_access_key_enabled       = var.shared_access_key_enabled
  allow_nested_items_to_be_public = var.allow_nested_items_to_be_public
  public_network_access_enabled   = var.public_network_access_enabled

  blob_properties {
    versioning_enabled            = var.blob_versioning_enabled
    change_feed_enabled           = var.blob_change_feed_enabled
    change_feed_retention_in_days = var.blob_change_feed_enabled ? 7 : null

    dynamic "delete_retention_policy" {
      for_each = var.blob_delete_retention_days > 0 ? [1] : []

      content {
        days = var.blob_delete_retention_days
      }
    }

    dynamic "container_delete_retention_policy" {
      for_each = var.container_delete_retention_days > 0 ? [1] : []

      content {
        days = var.container_delete_retention_days
      }
    }
  }

  dynamic "network_rules" {
    for_each = local.network_rules_required ? [1] : []

    content {
      default_action             = var.network_rules_default_action
      bypass                     = var.network_rules_bypass
      ip_rules                   = var.allowed_ip_rules
      virtual_network_subnet_ids = var.allowed_subnet_ids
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

resource "azurerm_storage_container" "this" {
  for_each = var.containers

  name                  = each.key
  storage_account_id    = azurerm_storage_account.this.id
  container_access_type = each.value.access_type
  metadata              = each.value.metadata
}

resource "azurerm_storage_queue" "this" {
  for_each = toset(var.queues)

  name               = each.value
  storage_account_id = azurerm_storage_account.this.id
}

resource "azurerm_storage_table" "this" {
  for_each = toset(var.tables)

  name                 = each.value
  storage_account_name = azurerm_storage_account.this.name
}

resource "azurerm_storage_share" "this" {
  for_each = var.file_shares

  name               = each.key
  storage_account_id = azurerm_storage_account.this.id
  quota              = each.value.quota_gb
}

resource "azurerm_monitor_diagnostic_setting" "blob" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = "${azurerm_storage_account.this.id}/blobServices/default"
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "StorageRead"
  }

  enabled_log {
    category = "StorageWrite"
  }

  enabled_log {
    category = "StorageDelete"
  }

  enabled_metric {
    category = "Transaction"
  }
}
