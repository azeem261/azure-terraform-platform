# Environment composition root.
#
# One state file per environment. The foundation always applies; each add-on stack is
# gated on its *_enabled flag, so a .tfvars file decides what this environment
# actually contains. Turning a flag off destroys that stack's resources on the next
# apply -- read the plan.
#
# Order of dependency is implicit: every add-on takes local.foundation, so Terraform
# builds the network, vault and workspace before anything that needs them.

module "foundation" {
  source = "../../stacks/platform-foundation"

  workload    = var.workload
  environment = var.environment
  location    = var.location
  instance    = var.instance
  owner       = var.owner
  cost_center = var.cost_center
  criticality = var.criticality
  extra_tags  = var.extra_tags
  repository  = var.repository

  address_space = var.address_space
  # Fall back to the stack's built-in subnet layout when the env does not override it.
  subnets = var.subnets == null ? {} : var.subnets

  log_retention_days = var.log_retention_days
  log_daily_quota_gb = var.log_daily_quota_gb

  key_vault_purge_protection_enabled   = var.key_vault_purge_protection_enabled
  key_vault_soft_delete_retention_days = var.key_vault_soft_delete_retention_days
  key_vault_admin_principal_ids        = var.key_vault_admin_principal_ids

  storage_replication_type = var.storage_replication_type
  storage_containers       = var.storage_containers

  bastion_enabled   = var.bastion_enabled
  private_dns_zones = var.private_dns_zones

  route_tables = var.route_tables
  nat_gateways = var.nat_gateways

  grafana_enabled               = var.grafana_enabled
  grafana_sku                   = var.grafana_sku
  grafana_admin_principal_ids   = var.grafana_admin_principal_ids
  grafana_viewer_principal_ids  = var.grafana_viewer_principal_ids
  grafana_monitor_reader_scopes = var.grafana_monitor_reader_scopes

  resource_group_delete_lock_enabled = var.resource_group_delete_lock_enabled
}

locals {
  # The single object every add-on stack consumes, so names, tags, subnets and shared
  # services are derived in exactly one place.
  foundation = {
    resource_group_name                    = module.foundation.resource_group_name
    location                               = module.foundation.location
    tags                                   = module.foundation.tags
    names                                  = module.foundation.naming.names
    subnet_ids                             = module.foundation.subnet_ids
    log_analytics_workspace_id             = module.foundation.log_analytics_workspace_id
    key_vault_id                           = module.foundation.key_vault_id
    storage_account_id                     = module.foundation.storage_account_id
    storage_account_name                   = module.foundation.storage_account_name
    application_insights_id                = module.foundation.application_insights_id
    application_insights_connection_string = module.foundation.application_insights_connection_string
    private_dns_zone_ids                   = module.foundation.private_dns_zone_ids
    well_known_private_dns_zones           = module.foundation.well_known_private_dns_zones
  }
}

module "aks" {
  source = "../../stacks/aks-platform"
  count  = var.aks_enabled ? 1 : 0

  foundation = {
    resource_group_name        = local.foundation.resource_group_name
    location                   = local.foundation.location
    tags                       = local.foundation.tags
    names                      = local.foundation.names
    subnet_ids                 = local.foundation.subnet_ids
    log_analytics_workspace_id = local.foundation.log_analytics_workspace_id
    key_vault_id               = local.foundation.key_vault_id
    private_dns_zone_ids       = local.foundation.private_dns_zone_ids
  }

  kubernetes_version = var.aks.kubernetes_version
  sku_tier           = var.aks.sku_tier

  registry_enabled = var.aks.registry_enabled
  registry_sku     = var.aks.registry_sku

  default_node_pool     = var.aks.default_node_pool
  additional_node_pools = var.aks.additional_node_pools

  private_cluster_enabled         = var.aks.private_cluster_enabled
  api_server_authorized_ip_ranges = var.aks.api_server_authorized_ip_ranges
  entra_admin_group_object_ids    = var.aks.entra_admin_group_object_ids
  local_account_disabled          = var.aks.local_account_disabled

  service_cidr   = var.aks.service_cidr
  dns_service_ip = var.aks.dns_service_ip
  pod_cidr       = var.aks.pod_cidr

  keda_enabled               = var.aks.keda_enabled
  web_app_routing_enabled    = var.aks.web_app_routing_enabled
  microsoft_defender_enabled = var.aks.microsoft_defender_enabled

  workload_identities = var.aks.workload_identities
}

module "ai" {
  source = "../../stacks/ai-platform"
  count  = var.ai_enabled ? 1 : 0

  foundation = {
    resource_group_name        = local.foundation.resource_group_name
    location                   = local.foundation.location
    tags                       = local.foundation.tags
    names                      = local.foundation.names
    subnet_ids                 = local.foundation.subnet_ids
    log_analytics_workspace_id = local.foundation.log_analytics_workspace_id
    key_vault_id               = local.foundation.key_vault_id
    storage_account_id         = local.foundation.storage_account_id
    application_insights_id    = local.foundation.application_insights_id
    private_dns_zone_ids       = local.foundation.private_dns_zone_ids
  }

  ai_services_enabled            = var.ai.ai_services_enabled
  ai_services_kind               = var.ai.ai_services_kind
  ai_services_local_auth_enabled = var.ai.ai_services_local_auth_enabled
  ai_services_allowed_ip_rules   = var.ai.ai_services_allowed_ip_rules

  # Null means "take the stack default", which is a chat plus embedding pair.
  model_deployments = coalesce(var.ai.model_deployments, {
    "gpt-4o-mini" = {
      model_name = "gpt-4o-mini"
      capacity   = 30
    }
    "text-embedding-3-large" = {
      model_name = "text-embedding-3-large"
      capacity   = 30
    }
  })

  search_enabled         = var.ai.search_enabled
  search_sku             = var.ai.search_sku
  search_semantic_sku    = var.ai.search_semantic_sku
  search_replica_count   = var.ai.search_replica_count
  search_partition_count = var.ai.search_partition_count

  foundry_hub_enabled                    = var.ai.foundry_hub_enabled
  foundry_projects                       = var.ai.foundry_projects
  foundry_managed_network_isolation_mode = var.ai.foundry_managed_network_isolation_mode
  # Reuse the AKS registry for Foundry environment images when one exists.
  foundry_container_registry_id = coalesce(
    var.ai.foundry_container_registry_id,
    var.aks_enabled ? try(module.aks[0].registry_id, null) : null,
  )

  ai_developer_principal_ids = var.ai.ai_developer_principal_ids
  application_principal_ids  = var.ai.application_principal_ids
}

module "apps" {
  source = "../../stacks/app-platform"
  count  = var.apps_enabled ? 1 : 0

  foundation = {
    resource_group_name                    = local.foundation.resource_group_name
    location                               = local.foundation.location
    tags                                   = local.foundation.tags
    names                                  = local.foundation.names
    subnet_ids                             = local.foundation.subnet_ids
    log_analytics_workspace_id             = local.foundation.log_analytics_workspace_id
    key_vault_id                           = local.foundation.key_vault_id
    application_insights_connection_string = local.foundation.application_insights_connection_string
    storage_account_name                   = local.foundation.storage_account_name
    storage_account_id                     = local.foundation.storage_account_id
  }

  app_service_enabled                  = var.apps.app_service_enabled
  app_service_sku                      = var.apps.app_service_sku
  app_service_runtime                  = var.apps.app_service_runtime
  app_service_app_settings             = var.apps.app_service_app_settings
  app_service_health_check_path        = var.apps.app_service_health_check_path
  app_service_staging_slot_enabled     = var.apps.app_service_staging_slot_enabled
  app_service_vnet_integration_enabled = var.apps.app_service_vnet_integration_enabled

  container_apps_enabled       = var.apps.container_apps_enabled
  container_apps               = var.apps.container_apps
  container_apps_internal_only = var.apps.container_apps_internal_only

  application_gateway_enabled  = var.apps.application_gateway_enabled
  application_gateway_waf_mode = var.apps.application_gateway_waf_mode

  function_app_enabled      = var.apps.function_app_enabled
  function_app_hosting_plan = var.apps.function_app_hosting_plan
  function_app_runtime      = var.apps.function_app_runtime
  function_app_settings     = var.apps.function_app_settings

  function_app_storage_uses_managed_identity = var.apps.function_app_storage_uses_managed_identity
  function_app_vnet_integration_enabled      = var.apps.function_app_vnet_integration_enabled
}

module "data" {
  source = "../../stacks/data-platform"
  count  = var.data_enabled ? 1 : 0

  foundation = {
    resource_group_name          = local.foundation.resource_group_name
    location                     = local.foundation.location
    tags                         = local.foundation.tags
    names                        = local.foundation.names
    subnet_ids                   = local.foundation.subnet_ids
    log_analytics_workspace_id   = local.foundation.log_analytics_workspace_id
    key_vault_id                 = local.foundation.key_vault_id
    private_dns_zone_ids         = local.foundation.private_dns_zone_ids
    well_known_private_dns_zones = local.foundation.well_known_private_dns_zones
  }

  postgresql_enabled                = var.data.postgresql_enabled
  postgresql_version                = var.data.postgresql_version
  postgresql_sku_name               = var.data.postgresql_sku_name
  postgresql_storage_mb             = var.data.postgresql_storage_mb
  postgresql_private_access_enabled = var.data.postgresql_private_access_enabled
  postgresql_high_availability_mode = var.data.postgresql_high_availability_mode
  postgresql_backup_retention_days  = var.data.postgresql_backup_retention_days
  postgresql_databases              = var.data.postgresql_databases
  postgresql_configurations         = var.data.postgresql_configurations
  postgresql_entra_administrator    = var.data.postgresql_entra_administrator

  cosmosdb_enabled           = var.data.cosmosdb_enabled
  cosmosdb_serverless        = var.data.cosmosdb_serverless
  cosmosdb_consistency_level = var.data.cosmosdb_consistency_level
  cosmosdb_databases         = var.data.cosmosdb_databases
  cosmosdb_containers        = var.data.cosmosdb_containers

  eventhub_enabled  = var.data.eventhub_enabled
  eventhub_sku      = var.data.eventhub_sku
  eventhub_capacity = var.data.eventhub_capacity
  event_hubs        = var.data.event_hubs

  private_endpoints_enabled = var.data.private_endpoints_enabled

  service_bus_enabled  = var.data.service_bus_enabled
  service_bus_sku      = var.data.service_bus_sku
  service_bus_capacity = var.data.service_bus_capacity
  service_bus_queues   = var.data.service_bus_queues
  service_bus_topics   = var.data.service_bus_topics

  redis_enabled            = var.data.redis_enabled
  redis_sku_name           = var.data.redis_sku_name
  redis_family             = var.data.redis_family
  redis_capacity           = var.data.redis_capacity
  redis_maxmemory_policy   = var.data.redis_maxmemory_policy
  redis_entra_auth_enabled = var.data.redis_entra_auth_enabled
}

module "vms" {
  source = "../../stacks/vm-workload"
  count  = var.vms_enabled ? 1 : 0

  foundation = {
    resource_group_name        = local.foundation.resource_group_name
    location                   = local.foundation.location
    tags                       = local.foundation.tags
    names                      = local.foundation.names
    subnet_ids                 = local.foundation.subnet_ids
    log_analytics_workspace_id = local.foundation.log_analytics_workspace_id
    key_vault_id               = local.foundation.key_vault_id
  }

  subnet_key          = var.vms.subnet_key
  linux_vms           = var.vms.linux_vms
  windows_vms         = var.vms.windows_vms
  scale_sets          = var.vms.scale_sets
  vm_role_assignments = var.vms.vm_role_assignments
}
