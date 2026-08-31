# Data platform: PostgreSQL, Cosmos DB and Event Hubs, with optional private
# endpoints.
#
# Note the asymmetry in how private networking works across these three services,
# because it trips people up:
#
#   PostgreSQL  - VNet *injection*. The server lives in a delegated subnet and needs
#                 no private endpoint. This is chosen at creation and is permanent.
#   Cosmos DB   - private *endpoint*, plus its privatelink DNS zone.
#   Event Hubs  - private endpoint, Premium SKU only for the endpoint itself.
#
# So postgresql_private_access_enabled and private_endpoints_enabled are separate
# switches doing genuinely different things, not two names for the same idea.

locals {
  postgres_created = var.postgresql_enabled
  cosmos_created   = var.cosmosdb_enabled
  eventhub_created = var.eventhub_enabled

  zones = var.foundation.private_dns_zone_ids
  names = var.foundation.well_known_private_dns_zones

  # Private endpoints to create, built only for services that exist and whose DNS
  # zone is present in the foundation.
  private_endpoints = merge(
    local.cosmos_created && var.private_endpoints_enabled ? {
      cosmos = {
        resource_id       = module.cosmosdb[0].id
        subresource_names = ["Sql"]
        zone_ids          = try([local.zones[local.names["cosmos_sql"]]], [])
      }
    } : {},
    local.eventhub_created && var.private_endpoints_enabled && var.eventhub_sku == "Premium" ? {
      eventhub = {
        resource_id       = module.eventhub[0].namespace_id
        subresource_names = ["namespace"]
        zone_ids          = try([local.zones[local.names["eventhub"]]], [])
      }
    } : {},
  )
}

module "postgresql" {
  source = "../../modules/postgresql-flexible"
  count  = var.postgresql_enabled ? 1 : 0

  name                = var.foundation.names["postgresql_server"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  postgresql_version = var.postgresql_version
  sku_name           = var.postgresql_sku_name
  storage_mb         = var.postgresql_storage_mb

  # VNet injection: the server sits in the delegated data subnet.
  delegated_subnet_id = var.postgresql_private_access_enabled ? var.foundation.subnet_ids["data"] : null
  private_dns_zone_id = var.postgresql_private_access_enabled ? try(local.zones[local.names["postgresql"]], null) : null

  high_availability_mode = var.postgresql_high_availability_mode
  backup_retention_days  = var.postgresql_backup_retention_days

  databases             = var.postgresql_databases
  server_configurations = var.postgresql_configurations
  entra_administrator   = var.postgresql_entra_administrator

  # Storing the generated admin password in the platform vault gives operators a
  # supported way to retrieve it instead of reading Terraform state.
  key_vault_id = var.foundation.key_vault_id

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "cosmosdb" {
  source = "../../modules/cosmosdb"
  count  = var.cosmosdb_enabled ? 1 : 0

  name                = var.foundation.names["cosmosdb_account"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  serverless_enabled = var.cosmosdb_serverless
  consistency_level  = var.cosmosdb_consistency_level

  sql_databases  = var.cosmosdb_databases
  sql_containers = var.cosmosdb_containers

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "eventhub" {
  source = "../../modules/eventhub"
  count  = var.eventhub_enabled ? 1 : 0

  namespace_name      = var.foundation.names["eventhub_namespace"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  sku      = var.eventhub_sku
  capacity = var.eventhub_capacity

  event_hubs = var.event_hubs

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "service_bus" {
  source = "../../modules/service-bus"
  count  = var.service_bus_enabled ? 1 : 0

  namespace_name      = var.foundation.names["servicebus_namespace"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  sku      = var.service_bus_sku
  capacity = var.service_bus_capacity

  queues = var.service_bus_queues
  topics = var.service_bus_topics

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "redis" {
  source = "../../modules/redis"
  count  = var.redis_enabled ? 1 : 0

  name                = var.foundation.names["redis_cache"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  sku_name = var.redis_sku_name
  family   = var.redis_family
  capacity = var.redis_capacity

  maxmemory_policy                        = var.redis_maxmemory_policy
  active_directory_authentication_enabled = var.redis_entra_auth_enabled

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "private_endpoint" {
  source   = "../../modules/private-endpoint"
  for_each = local.private_endpoints

  name                = "pep-${each.key}-${var.foundation.names["resource_group"]}"
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  subnet_id                      = var.foundation.subnet_ids["endpoints"]
  private_connection_resource_id = each.value.resource_id
  subresource_names              = each.value.subresource_names
  private_dns_zone_ids           = each.value.zone_ids
}
