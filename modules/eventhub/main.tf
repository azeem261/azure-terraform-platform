# Event Hubs namespace, hubs, consumer groups and optional capture.
#
# partition_count is the thing to get right up front: it caps consumer parallelism
# (one active consumer per partition per group), cannot be reduced, and cannot be
# increased at all on Basic and Standard. Size it for peak consumers, not today's.
#
# Note that network_rulesets is a typed attribute in azurerm 4.x rather than a nested
# block, so it is assigned a list of objects below instead of a dynamic block.

locals {
  network_rules_required = var.sku != "Basic" && (
    var.network_rules_default_action == "Deny" ||
    length(var.allowed_ip_rules) > 0 ||
    length(var.allowed_subnet_ids) > 0
  )

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null

  # Flatten hub -> consumer groups into a single map for for_each.
  consumer_groups = merge([
    for hub_name, hub in var.event_hubs : {
      for group in hub.consumer_groups : "${hub_name}/${group}" => {
        hub_name = hub_name
        group    = group
      }
    }
  ]...)
}

resource "azurerm_eventhub_namespace" "this" {
  name                = var.namespace_name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku
  capacity            = var.capacity

  auto_inflate_enabled     = var.sku == "Standard" ? var.auto_inflate_enabled : false
  maximum_throughput_units = var.sku == "Standard" && var.auto_inflate_enabled ? var.maximum_throughput_units : null

  public_network_access_enabled = var.public_network_access_enabled
  local_authentication_enabled  = var.local_authentication_enabled
  minimum_tls_version           = var.minimum_tls_version

  network_rulesets = local.network_rules_required ? [{
    default_action                 = var.network_rules_default_action
    public_network_access_enabled  = var.public_network_access_enabled
    trusted_service_access_enabled = true

    ip_rule = [
      for cidr in var.allowed_ip_rules : {
        ip_mask = cidr
        action  = "Allow"
      }
    ]

    virtual_network_rule = [
      for subnet_id in var.allowed_subnet_ids : {
        subnet_id                                       = subnet_id
        ignore_missing_virtual_network_service_endpoint = false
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

resource "azurerm_eventhub" "this" {
  for_each = var.event_hubs

  name              = each.key
  namespace_id      = azurerm_eventhub_namespace.this.id
  partition_count   = each.value.partition_count
  message_retention = each.value.message_retention

  dynamic "capture_description" {
    for_each = each.value.capture_enabled && var.sku != "Basic" ? [1] : []

    content {
      enabled             = true
      encoding            = "Avro"
      interval_in_seconds = each.value.capture_interval_in_seconds
      size_limit_in_bytes = each.value.capture_size_limit_in_bytes
      skip_empty_archives = each.value.capture_skip_empty_archives

      destination {
        name                = "EventHubArchive.AzureBlockBlob"
        storage_account_id  = each.value.capture_storage_account_id
        blob_container_name = each.value.capture_blob_container_name
        archive_name_format = "{Namespace}/{EventHub}/{PartitionId}/{Year}/{Month}/{Day}/{Hour}/{Minute}/{Second}"
      }
    }
  }
}

resource "azurerm_eventhub_consumer_group" "this" {
  for_each = local.consumer_groups

  name                = each.value.group
  eventhub_name       = azurerm_eventhub.this[each.value.hub_name].name
  namespace_name      = azurerm_eventhub_namespace.this.name
  resource_group_name = var.resource_group_name
}

resource "azurerm_eventhub_namespace_authorization_rule" "this" {
  for_each = var.authorization_rules

  name                = each.key
  namespace_name      = azurerm_eventhub_namespace.this.name
  resource_group_name = var.resource_group_name

  listen = each.value.listen
  send   = each.value.send
  manage = each.value.manage
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_eventhub_namespace.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "OperationalLogs"
  }

  enabled_log {
    category = "AutoScaleLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
