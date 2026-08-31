# Linux App Service plan and web app.
#
# The runtime object is deliberately a single variable with one field per stack, so a
# stack file says { node_version = "20-lts" } instead of nesting an
# application_stack block. Setting more than one field is a configuration error the
# Azure API will reject.

locals {
  create_plan = var.service_plan_id == null
  plan_id     = local.create_plan ? azurerm_service_plan.this[0].id : var.service_plan_id

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null
  using_docker        = var.runtime.docker_image_name != null

  # App Insights wiring, merged under the caller's settings so an explicit value wins.
  telemetry_settings = var.application_insights_connection_string == null ? {} : {
    APPLICATIONINSIGHTS_CONNECTION_STRING      = var.application_insights_connection_string
    ApplicationInsightsAgent_EXTENSION_VERSION = "~3"
    XDT_MicrosoftApplicationInsights_Mode      = "recommended"
  }

  app_settings = merge(local.telemetry_settings, var.app_settings)
}

resource "azurerm_service_plan" "this" {
  count = local.create_plan ? 1 : 0

  name                = coalesce(var.service_plan_name, "asp-${var.name}")
  resource_group_name = var.resource_group_name
  location            = var.location
  os_type             = "Linux"
  sku_name            = var.sku_name
  worker_count        = var.worker_count

  zone_balancing_enabled = var.zone_balancing_enabled

  tags = var.tags
}

resource "azurerm_linux_web_app" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  service_plan_id     = local.plan_id

  https_only                    = var.https_only
  public_network_access_enabled = var.public_network_access_enabled

  virtual_network_subnet_id = var.vnet_integration_subnet_id

  app_settings = local.app_settings

  site_config {
    always_on           = var.always_on
    health_check_path   = var.health_check_path
    minimum_tls_version = var.minimum_tls_version

    # Azure requires a container registry credential mode for Docker apps; managed
    # identity avoids storing registry passwords in app settings.
    container_registry_use_managed_identity = local.using_docker

    application_stack {
      dotnet_version = var.runtime.dotnet_version
      node_version   = var.runtime.node_version
      python_version = var.runtime.python_version
      java_version   = var.runtime.java_version
      php_version    = var.runtime.php_version
      go_version     = var.runtime.go_version

      docker_image_name   = var.runtime.docker_image_name
      docker_registry_url = var.runtime.docker_registry_url
    }

    dynamic "ip_restriction" {
      for_each = var.ip_restrictions

      content {
        name                      = ip_restriction.key
        priority                  = ip_restriction.value.priority
        action                    = ip_restriction.value.action
        ip_address                = ip_restriction.value.ip_address
        service_tag               = ip_restriction.value.service_tag
        virtual_network_subnet_id = ip_restriction.value.virtual_network_subnet_id
      }
    }
  }

  dynamic "connection_string" {
    for_each = nonsensitive(keys(var.connection_strings))

    content {
      name  = connection_string.value
      type  = var.connection_strings[connection_string.value].type
      value = var.connection_strings[connection_string.value].value
    }
  }

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  logs {
    detailed_error_messages = true
    failed_request_tracing  = true

    http_logs {
      file_system {
        retention_in_days = 7
        retention_in_mb   = 35
      }
    }
  }

  tags = var.tags
}

resource "azurerm_linux_web_app_slot" "staging" {
  count = var.staging_slot_enabled ? 1 : 0

  name           = "staging"
  app_service_id = azurerm_linux_web_app.this.id

  https_only                = var.https_only
  virtual_network_subnet_id = var.vnet_integration_subnet_id
  app_settings              = local.app_settings

  site_config {
    always_on           = var.always_on
    health_check_path   = var.health_check_path
    minimum_tls_version = var.minimum_tls_version

    container_registry_use_managed_identity = local.using_docker

    application_stack {
      dotnet_version = var.runtime.dotnet_version
      node_version   = var.runtime.node_version
      python_version = var.runtime.python_version
      java_version   = var.runtime.java_version
      php_version    = var.runtime.php_version
      go_version     = var.runtime.go_version

      docker_image_name   = var.runtime.docker_image_name
      docker_registry_url = var.runtime.docker_registry_url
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
  target_resource_id         = azurerm_linux_web_app.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "AppServiceHTTPLogs"
  }

  enabled_log {
    category = "AppServiceConsoleLogs"
  }

  enabled_log {
    category = "AppServiceAppLogs"
  }

  enabled_log {
    category = "AppServiceAuditLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
