# Azure Cache for Redis.
#
# The two decisions that bite later:
#   1. Scaling down is not supported. A cache can grow but not shrink, so start
#      smaller than you think and scale up.
#   2. Without Premium persistence, a restart or failover loses everything in the
#      cache. That is fine for a cache and fatal for a session store or job queue --
#      decide which one you are building before picking a SKU.
#
# Premium-only features are gated behind a local so they are skipped rather than
# failing at apply with an unhelpful SKU error.

locals {
  premium = var.sku_name == "Premium"

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null

  persistence_enabled = local.premium && var.rdb_backup_enabled
}

resource "azurerm_redis_cache" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  sku_name = var.sku_name
  family   = var.family
  capacity = var.capacity

  redis_version        = var.redis_version
  minimum_tls_version  = var.minimum_tls_version
  non_ssl_port_enabled = var.non_ssl_port_enabled

  public_network_access_enabled      = var.public_network_access_enabled
  access_keys_authentication_enabled = var.access_keys_authentication_enabled

  # Premium-only topology settings.
  shard_count          = local.premium && var.shard_count > 0 ? var.shard_count : null
  replicas_per_primary = local.premium ? var.replicas_per_primary : null
  zones                = local.premium && length(var.zones) > 0 ? var.zones : null
  subnet_id            = local.premium ? var.subnet_id : null

  redis_configuration {
    maxmemory_policy                        = var.maxmemory_policy
    maxmemory_reserved                      = var.maxmemory_reserved
    maxfragmentationmemory_reserved         = var.maxfragmentationmemory_reserved
    active_directory_authentication_enabled = var.active_directory_authentication_enabled

    rdb_backup_enabled            = local.persistence_enabled
    rdb_backup_frequency          = local.persistence_enabled ? var.rdb_backup_frequency : null
    rdb_storage_connection_string = local.persistence_enabled ? var.rdb_storage_connection_string : null
  }

  dynamic "patch_schedule" {
    for_each = local.premium ? var.patch_schedule : []

    content {
      day_of_week    = patch_schedule.value.day_of_week
      start_hour_utc = patch_schedule.value.start_hour_utc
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

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_redis_cache.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "ConnectedClientList"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
