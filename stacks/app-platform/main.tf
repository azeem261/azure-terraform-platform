# App platform: App Service and/or Container Apps, optionally fronted by
# Application Gateway with WAF.
#
# App Service and Container Apps are enabled independently rather than as an
# either/or switch, because a real estate often runs both -- a legacy web app on App
# Service alongside newer services on Container Apps.
#
# When application_gateway_enabled is true and you pass no explicit sites, the stack
# derives them from whatever it created, so the common case needs no duplicated
# backend configuration.

locals {
  app_service_created    = var.app_service_enabled
  container_apps_created = var.container_apps_enabled && length(var.container_apps) > 0

  # Functions need a runtime storage account; fall back to the foundation's.
  function_storage_name = coalesce(var.function_app_storage_account_name, var.foundation.storage_account_name)
  function_app_created  = var.function_app_enabled && local.function_storage_name != null

  # A gateway site needs every field present, since the sites variable is a strict
  # object type. These are the shared defaults for the auto-derived entries.
  site_defaults = {
    host_names                          = []
    frontend_port                       = 80
    frontend_https                      = false
    use_private_frontend                = false
    backend_ip_addresses                = []
    backend_port                        = 443
    backend_protocol                    = "Https"
    probe_status_codes                  = ["200-399"]
    pick_host_name_from_backend         = true
    cookie_based_affinity               = "Disabled"
    request_timeout                     = 30
    ssl_certificate_key_vault_secret_id = null
    redirect_http_to_https              = false
  }

  derived_app_service_site = local.app_service_created ? {
    webapp = merge(local.site_defaults, {
      priority      = 100
      backend_fqdns = [module.app_service[0].default_hostname]
      probe_path    = coalesce(var.app_service_health_check_path, "/")
    })
  } : {}

  derived_container_app_sites = local.container_apps_created ? {
    for app_name, fqdn in module.container_apps[0].app_fqdns :
    "ca-${app_name}" => merge(local.site_defaults, {
      priority      = 200 + index(sort(keys(module.container_apps[0].app_fqdns)), app_name)
      backend_fqdns = [fqdn]
      probe_path    = "/"
    }) if fqdn != null
  } : {}

  gateway_sites = length(var.application_gateway_sites) > 0 ? var.application_gateway_sites : merge(
    local.derived_app_service_site,
    local.derived_container_app_sites,
  )
}

module "app_service" {
  source = "../../modules/app-service"
  count  = var.app_service_enabled ? 1 : 0

  name                = var.foundation.names["web_app"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  service_plan_name = var.foundation.names["service_plan"]
  sku_name          = var.app_service_sku
  runtime           = var.app_service_runtime

  # always_on is unsupported on the shared-compute Free and B1 tiers.
  always_on         = !contains(["F1", "B1"], var.app_service_sku)
  health_check_path = var.app_service_health_check_path
  app_settings      = var.app_service_app_settings

  staging_slot_enabled = var.app_service_staging_slot_enabled

  vnet_integration_subnet_id = var.app_service_vnet_integration_enabled ? var.foundation.subnet_ids["apps"] : null

  application_insights_connection_string = var.foundation.application_insights_connection_string
  log_analytics_workspace_id             = var.foundation.log_analytics_workspace_id
}

module "container_apps" {
  source = "../../modules/container-apps"
  count  = var.container_apps_enabled ? 1 : 0

  environment_name    = var.foundation.names["container_app_environment"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id

  # Container Apps requires its own subnet, and the foundation's apps subnet is
  # delegated to App Service. Passing null gives a managed public environment; to run
  # it VNet-injected, add a dedicated /23 subnet to the foundation and pass it here.
  infrastructure_subnet_id       = null
  internal_load_balancer_enabled = var.container_apps_internal_only

  apps    = var.container_apps
  secrets = var.container_apps_secrets
}

module "application_gateway" {
  source = "../../modules/application-gateway"
  count  = var.application_gateway_enabled ? 1 : 0

  name                = var.foundation.names["application_gateway"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  subnet_id = var.foundation.subnet_ids["appgw"]
  sites     = local.gateway_sites
  waf_mode  = var.application_gateway_waf_mode

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "function_app" {
  source = "../../modules/function-app"
  count  = local.function_app_created ? 1 : 0

  name                = var.foundation.names["function_app"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  hosting_plan      = var.function_app_hosting_plan
  service_plan_name = "asp-${var.foundation.names["function_app"]}"
  runtime           = var.function_app_runtime
  app_settings      = var.function_app_settings

  storage_account_name          = local.function_storage_name
  storage_uses_managed_identity = var.function_app_storage_uses_managed_identity

  vnet_integration_subnet_id = var.function_app_vnet_integration_enabled ? var.foundation.subnet_ids["apps"] : null

  application_insights_connection_string = var.foundation.application_insights_connection_string
  log_analytics_workspace_id             = var.foundation.log_analytics_workspace_id
}

# Let the apps read secrets from the platform Key Vault, so app settings can use
# @Microsoft.KeyVault(SecretUri=...) references instead of literal values.
module "app_key_vault_access" {
  source = "../../modules/role-assignment"

  assignments = merge(
    local.app_service_created && var.foundation.key_vault_id != null ? {
      app_service_secrets = {
        scope                = var.foundation.key_vault_id
        principal_id         = module.app_service[0].identity_principal_id
        role_definition_name = "Key Vault Secrets User"
        principal_type       = "ServicePrincipal"
      }
    } : {},
    local.container_apps_created && var.foundation.key_vault_id != null ? {
      for app_name, principal_id in module.container_apps[0].app_identity_principal_ids :
      "ca-${app_name}-secrets" => {
        scope                = var.foundation.key_vault_id
        principal_id         = principal_id
        role_definition_name = "Key Vault Secrets User"
        principal_type       = "ServicePrincipal"
      } if principal_id != null
    } : {},
    local.function_app_created && var.foundation.key_vault_id != null ? {
      function_app_secrets = {
        scope                = var.foundation.key_vault_id
        principal_id         = module.function_app[0].identity_principal_id
        role_definition_name = "Key Vault Secrets User"
        principal_type       = "ServicePrincipal"
      }
    } : {},
    # Runtime storage access for a keyless function app. Blob alone is not enough:
    # without Queue and Table, timer and durable triggers fail silently.
    local.function_app_created && var.function_app_storage_uses_managed_identity && var.foundation.storage_account_id != null ? {
      function_storage_blob = {
        scope                = var.foundation.storage_account_id
        principal_id         = module.function_app[0].identity_principal_id
        role_definition_name = "Storage Blob Data Owner"
        principal_type       = "ServicePrincipal"
      }
      function_storage_queue = {
        scope                = var.foundation.storage_account_id
        principal_id         = module.function_app[0].identity_principal_id
        role_definition_name = "Storage Queue Data Contributor"
        principal_type       = "ServicePrincipal"
      }
      function_storage_table = {
        scope                = var.foundation.storage_account_id
        principal_id         = module.function_app[0].identity_principal_id
        role_definition_name = "Storage Table Data Contributor"
        principal_type       = "ServicePrincipal"
      }
    } : {},
  )
}
