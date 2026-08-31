# Linux function app with its plan.
#
# `hosting_plan` is the only knob most callers need: it picks the plan SKU and then
# gates the features that SKU actually supports, so you cannot accidentally ask for
# VNet integration on a consumption plan and discover it at apply time.
#
# The storage account is not optional. The Functions runtime keeps trigger state,
# timer schedules and durable-function history there, and the app will not start
# without it. Prefer storage_uses_managed_identity over a key, but note the identity
# needs Blob Data Owner *plus* Queue and Table Data Contributor -- Blob alone leaves
# timer triggers silently broken.

locals {
  create_plan = var.service_plan_id == null

  # Plan SKU implied by the hosting model, unless overridden.
  default_sku = {
    consumption = "Y1"
    premium     = "EP1"
    dedicated   = "B1"
  }
  sku_name = coalesce(var.sku_name, local.default_sku[var.hosting_plan])

  plan_id = local.create_plan ? azurerm_service_plan.this[0].id : var.service_plan_id

  # Consumption cannot do VNet integration, always-on, or pre-warmed instances.
  consumption = var.hosting_plan == "consumption"
  elastic     = var.hosting_plan == "premium"

  vnet_subnet_id = local.consumption ? null : var.vnet_integration_subnet_id

  identity_enabled    = var.identity_type != "None"
  diagnostics_enabled = var.log_analytics_workspace_id != null
  using_docker        = var.runtime.docker_image_name != null

  telemetry_settings = var.application_insights_connection_string == null ? {} : {
    APPLICATIONINSIGHTS_CONNECTION_STRING = var.application_insights_connection_string
  }

  app_settings = merge(local.telemetry_settings, var.app_settings)
}

resource "azurerm_service_plan" "this" {
  count = local.create_plan ? 1 : 0

  name                = coalesce(var.service_plan_name, "asp-${var.name}")
  resource_group_name = var.resource_group_name
  location            = var.location
  os_type             = "Linux"
  sku_name            = local.sku_name

  maximum_elastic_worker_count = local.elastic ? var.maximum_elastic_worker_count : null

  tags = var.tags
}

resource "azurerm_linux_function_app" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  service_plan_id     = local.plan_id

  storage_account_name          = var.storage_account_name
  storage_account_access_key    = var.storage_uses_managed_identity ? null : var.storage_account_access_key
  storage_uses_managed_identity = var.storage_uses_managed_identity ? true : null

  functions_extension_version = var.functions_extension_version
  https_only                  = var.https_only
  builtin_logging_enabled     = true

  public_network_access_enabled = var.public_network_access_enabled
  virtual_network_subnet_id     = local.vnet_subnet_id

  app_settings = local.app_settings

  site_config {
    # Azure rejects always_on on the consumption plan.
    always_on           = local.consumption ? false : var.always_on
    minimum_tls_version = var.minimum_tls_version

    pre_warmed_instance_count = local.elastic ? var.pre_warmed_instance_count : null

    container_registry_use_managed_identity = local.using_docker

    application_stack {
      dotnet_version              = var.runtime.dotnet_version
      use_dotnet_isolated_runtime = var.runtime.use_dotnet_isolated_runtime
      node_version                = var.runtime.node_version
      python_version              = var.runtime.python_version
      java_version                = var.runtime.java_version
      powershell_core_version     = var.runtime.powershell_core_version

      docker {
        registry_url = var.runtime.docker_registry_url
        image_name   = var.runtime.docker_image_name
        image_tag    = "latest"
      }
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

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  tags = var.tags

  lifecycle {
    # Deployment tooling (func azure functionapp publish, zip deploy, CI) writes these,
    # and Terraform should not fight it on the next plan.
    ignore_changes = [
      app_settings["WEBSITE_RUN_FROM_PACKAGE"],
      tags["hidden-link: /app-insights-resource-id"],
    ]
  }
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_linux_function_app.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "FunctionAppLogs"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
