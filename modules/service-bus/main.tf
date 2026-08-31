# Service Bus namespace with queues, topics and subscriptions.
#
# Defaults are chosen so a message that cannot be processed ends up somewhere you can
# find it rather than being redelivered forever: dead-lettering on expiration is on,
# and max_delivery_count is 10. Check the dead-letter queue first when messages
# "disappear".
#
# Topic subscriptions are flattened from the nested topics map, because Terraform
# cannot for_each over a nested structure directly.

locals {
  # Premium-only features are gated so they are skipped rather than failing at apply.
  premium = var.sku == "Premium"

  network_rules_required = local.premium && (
    var.network_rules_default_action == "Deny" || length(var.allowed_ip_rules) > 0
  )

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null

  # Flatten topic -> subscriptions into one map keyed "topic/subscription".
  subscriptions = merge([
    for topic_name, topic in var.topics : {
      for sub_name, sub in topic.subscriptions : "${topic_name}/${sub_name}" => merge(sub, {
        topic_name = topic_name
        sub_name   = sub_name
      })
    }
  ]...)

  # Only subscriptions that actually declare a filter get a rule resource.
  subscription_filters = {
    for key, sub in local.subscriptions : key => sub
    if sub.sql_filter != null
  }
}

resource "azurerm_servicebus_namespace" "this" {
  name                = var.namespace_name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku

  capacity                     = local.premium ? var.capacity : 0
  premium_messaging_partitions = local.premium ? var.premium_messaging_partitions : 0

  local_auth_enabled            = var.local_auth_enabled
  public_network_access_enabled = var.public_network_access_enabled
  minimum_tls_version           = var.minimum_tls_version

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  dynamic "network_rule_set" {
    for_each = local.network_rules_required ? [1] : []

    content {
      default_action                = var.network_rules_default_action
      public_network_access_enabled = var.public_network_access_enabled
      trusted_services_allowed      = true
      ip_rules                      = var.allowed_ip_rules
    }
  }

  tags = var.tags
}

resource "azurerm_servicebus_queue" "this" {
  for_each = var.queues

  name         = each.key
  namespace_id = azurerm_servicebus_namespace.this.id

  max_size_in_megabytes = each.value.max_size_in_megabytes
  default_message_ttl   = each.value.default_message_ttl
  lock_duration         = each.value.lock_duration

  max_delivery_count                   = each.value.max_delivery_count
  dead_lettering_on_message_expiration = each.value.dead_lettering_on_message_expiration
  requires_session                     = each.value.requires_session
  partitioning_enabled                 = each.value.partitioning_enabled
  batched_operations_enabled           = each.value.batched_operations_enabled

  requires_duplicate_detection            = each.value.requires_duplicate_detection
  duplicate_detection_history_time_window = each.value.requires_duplicate_detection ? each.value.duplicate_detection_history_time_window : null

  # Express entities are unavailable on Premium.
  express_enabled = local.premium ? false : each.value.express_enabled
}

resource "azurerm_servicebus_topic" "this" {
  # Basic namespaces support queues only.
  for_each = var.sku == "Basic" ? {} : var.topics

  name         = each.key
  namespace_id = azurerm_servicebus_namespace.this.id

  max_size_in_megabytes      = each.value.max_size_in_megabytes
  default_message_ttl        = each.value.default_message_ttl
  partitioning_enabled       = each.value.partitioning_enabled
  batched_operations_enabled = each.value.batched_operations_enabled

  requires_duplicate_detection = each.value.requires_duplicate_detection
}

resource "azurerm_servicebus_subscription" "this" {
  for_each = var.sku == "Basic" ? {} : local.subscriptions

  name     = each.value.sub_name
  topic_id = azurerm_servicebus_topic.this[each.value.topic_name].id

  max_delivery_count  = each.value.max_delivery_count
  lock_duration       = each.value.lock_duration
  default_message_ttl = each.value.default_message_ttl
  requires_session    = each.value.requires_session

  dead_lettering_on_message_expiration      = each.value.dead_lettering_on_message_expiration
  dead_lettering_on_filter_evaluation_error = each.value.dead_lettering_on_filter_evaluation_error
}

resource "azurerm_servicebus_subscription_rule" "this" {
  for_each = var.sku == "Basic" ? {} : local.subscription_filters

  name            = "sql-filter"
  subscription_id = azurerm_servicebus_subscription.this[each.key].id
  filter_type     = "SqlFilter"
  sql_filter      = each.value.sql_filter
}

resource "azurerm_role_assignment" "this" {
  for_each = var.role_assignments

  scope                            = azurerm_servicebus_namespace.this.id
  role_definition_name             = each.value.role_definition_name
  principal_id                     = each.value.principal_id
  principal_type                   = each.value.principal_type
  skip_service_principal_aad_check = true
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_servicebus_namespace.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "OperationalLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
