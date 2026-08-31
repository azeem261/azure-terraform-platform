# Cosmos DB (SQL API) account with databases and containers.
#
# Permanent-at-creation decisions: free_tier_enabled, the partition key on every
# container, and moving from Periodic to Continuous backup (one-way). Serverless is
# also an account-level mode, not a per-container setting, and it excludes provisioned
# throughput everywhere -- which is why throughput inputs are forced to null below
# rather than failing at apply.

locals {
  # Serverless accounts reject any throughput setting anywhere.
  serverless = var.serverless_enabled

  capabilities = local.serverless ? ["EnableServerless"] : []

  network_filter_used = length(var.allowed_ip_ranges) > 0 || length(var.allowed_subnet_ids) > 0

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null

  continuous_backup = var.backup.type == "Continuous"
}

resource "azurerm_cosmosdb_account" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  offer_type          = "Standard"
  kind                = "GlobalDocumentDB"

  automatic_failover_enabled       = var.automatic_failover_enabled
  multiple_write_locations_enabled = local.serverless ? false : var.multiple_write_locations_enabled
  free_tier_enabled                = var.free_tier_enabled

  public_network_access_enabled     = var.public_network_access_enabled
  is_virtual_network_filter_enabled = local.network_filter_used
  ip_range_filter                   = var.allowed_ip_ranges
  local_authentication_disabled     = var.local_authentication_disabled

  consistency_policy {
    consistency_level       = var.consistency_level
    max_staleness_prefix    = var.consistency_level == "BoundedStaleness" ? var.max_staleness_prefix : null
    max_interval_in_seconds = var.consistency_level == "BoundedStaleness" ? var.max_interval_in_seconds : null
  }

  # Primary region, always failover priority 0.
  geo_location {
    location          = var.location
    failover_priority = 0
    zone_redundant    = var.zone_redundant
  }

  dynamic "geo_location" {
    for_each = var.geo_locations

    content {
      location          = geo_location.key
      failover_priority = geo_location.value.failover_priority
      zone_redundant    = geo_location.value.zone_redundant
    }
  }

  dynamic "capabilities" {
    for_each = local.capabilities

    content {
      name = capabilities.value
    }
  }

  dynamic "virtual_network_rule" {
    for_each = var.allowed_subnet_ids

    content {
      id = virtual_network_rule.value
    }
  }

  backup {
    type                = var.backup.type
    interval_in_minutes = local.continuous_backup ? null : var.backup.interval_in_minutes
    retention_in_hours  = local.continuous_backup ? null : var.backup.retention_in_hours
    storage_redundancy  = local.continuous_backup ? null : var.backup.storage_redundancy
    tier                = local.continuous_backup ? var.backup.tier : null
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

resource "azurerm_cosmosdb_sql_database" "this" {
  for_each = var.sql_databases

  name                = each.key
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.this.name

  throughput = local.serverless ? null : each.value.throughput

  dynamic "autoscale_settings" {
    for_each = !local.serverless && each.value.autoscale_max_throughput != null ? [1] : []

    content {
      max_throughput = each.value.autoscale_max_throughput
    }
  }
}

resource "azurerm_cosmosdb_sql_container" "this" {
  for_each = var.sql_containers

  name                = split("/", each.key)[1]
  resource_group_name = var.resource_group_name
  account_name        = azurerm_cosmosdb_account.this.name
  database_name       = azurerm_cosmosdb_sql_database.this[split("/", each.key)[0]].name

  partition_key_paths   = each.value.partition_key_paths
  partition_key_version = each.value.partition_key_version
  default_ttl           = each.value.default_ttl_seconds

  throughput = local.serverless ? null : each.value.throughput

  dynamic "autoscale_settings" {
    for_each = !local.serverless && each.value.autoscale_max_throughput != null ? [1] : []

    content {
      max_throughput = each.value.autoscale_max_throughput
    }
  }

  dynamic "unique_key" {
    for_each = each.value.unique_keys

    content {
      paths = unique_key.value
    }
  }
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_cosmosdb_account.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "DataPlaneRequests"
  }

  enabled_log {
    category = "QueryRuntimeStatistics"
  }

  enabled_log {
    category = "ControlPlaneRequests"
  }

  enabled_metric {
    category = "Requests"
  }
}
