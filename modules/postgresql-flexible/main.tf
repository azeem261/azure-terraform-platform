# PostgreSQL Flexible Server with databases, parameters and optional Entra ID auth.
#
# Decisions that are permanent at creation time, so get them right first:
#   - Private access (delegated_subnet_id) versus public access. You cannot convert a
#     server between the two afterwards; you migrate.
#   - geo_redundant_backup_enabled.
#   - Storage can grow but never shrink.
#
# High availability is unavailable on Burstable (B_) SKUs, which is the usual cause of
# "HA is not supported for this SKU" on a first prod apply.

locals {
  generate_password = var.administrator_password == null
  admin_password    = local.generate_password ? random_password.admin[0].result : var.administrator_password

  store_in_vault = local.generate_password && var.key_vault_id != null

  private_access = var.delegated_subnet_id != null
  ha_enabled     = var.high_availability_mode != null

  diagnostics_enabled = var.log_analytics_workspace_id != null
}

resource "random_password" "admin" {
  count = local.generate_password ? 1 : 0

  length      = 32
  special     = true
  min_upper   = 2
  min_lower   = 2
  min_numeric = 2
  min_special = 2
  # Avoid characters that break URL-encoded connection strings.
  override_special = "-_=+"
}

resource "azurerm_postgresql_flexible_server" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  version             = var.postgresql_version
  sku_name            = var.sku_name

  storage_mb        = var.storage_mb
  storage_tier      = var.storage_tier
  auto_grow_enabled = var.auto_grow_enabled

  zone = var.zone

  administrator_login    = var.password_authentication_enabled ? var.administrator_login : null
  administrator_password = var.password_authentication_enabled ? local.admin_password : null

  authentication {
    active_directory_auth_enabled = var.entra_authentication_enabled
    password_auth_enabled         = var.password_authentication_enabled
    tenant_id                     = var.entra_authentication_enabled ? data.azurerm_client_config.current.tenant_id : null
  }

  delegated_subnet_id           = var.delegated_subnet_id
  private_dns_zone_id           = local.private_access ? var.private_dns_zone_id : null
  public_network_access_enabled = local.private_access ? false : var.public_network_access_enabled

  backup_retention_days        = var.backup_retention_days
  geo_redundant_backup_enabled = var.geo_redundant_backup_enabled

  dynamic "high_availability" {
    for_each = local.ha_enabled ? [1] : []

    content {
      mode                      = var.high_availability_mode
      standby_availability_zone = var.high_availability_mode == "ZoneRedundant" ? var.standby_availability_zone : null
    }
  }

  dynamic "maintenance_window" {
    for_each = var.maintenance_window == null ? [] : [var.maintenance_window]

    content {
      day_of_week  = maintenance_window.value.day_of_week
      start_hour   = maintenance_window.value.start_hour
      start_minute = maintenance_window.value.start_minute
    }
  }

  tags = var.tags

  lifecycle {
    # Azure picks the zone when unset; adopting its choice must not force replacement.
    ignore_changes = [zone, high_availability[0].standby_availability_zone]
  }
}

data "azurerm_client_config" "current" {}

resource "azurerm_postgresql_flexible_server_active_directory_administrator" "this" {
  count = var.entra_authentication_enabled && var.entra_administrator != null ? 1 : 0

  server_name         = azurerm_postgresql_flexible_server.this.name
  resource_group_name = var.resource_group_name
  tenant_id           = data.azurerm_client_config.current.tenant_id
  object_id           = var.entra_administrator.object_id
  principal_name      = var.entra_administrator.principal_name
  principal_type      = var.entra_administrator.principal_type
}

resource "azurerm_postgresql_flexible_server_database" "this" {
  for_each = var.databases

  name      = each.key
  server_id = azurerm_postgresql_flexible_server.this.id
  charset   = each.value.charset
  collation = each.value.collation

  lifecycle {
    # Dropping a database silently on a rename would be catastrophic.
    prevent_destroy = false
  }
}

resource "azurerm_postgresql_flexible_server_firewall_rule" "this" {
  for_each = local.private_access ? {} : var.firewall_rules

  name             = each.key
  server_id        = azurerm_postgresql_flexible_server.this.id
  start_ip_address = each.value.start_ip
  end_ip_address   = each.value.end_ip
}

resource "azurerm_postgresql_flexible_server_configuration" "this" {
  for_each = var.server_configurations

  name      = each.key
  server_id = azurerm_postgresql_flexible_server.this.id
  value     = each.value
}

resource "azurerm_key_vault_secret" "admin_password" {
  count = local.store_in_vault ? 1 : 0

  name         = "${var.name}-admin-password"
  value        = local.admin_password
  key_vault_id = var.key_vault_id
  content_type = "text/plain"

  tags = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_postgresql_flexible_server.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "PostgreSQLLogs"
  }

  enabled_log {
    category = "PostgreSQLFlexSessions"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
