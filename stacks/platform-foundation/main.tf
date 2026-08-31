# Platform foundation: the shared base every workload stack attaches to.
#
# Creates naming and tagging, the resource group, Log Analytics (plus optional App
# Insights), Key Vault, the virtual network and its subnets, and optionally a storage
# account, Bastion, and private DNS zones.
#
# Everything downstream consumes this stack's outputs, so the add-on stacks
# (aks-platform, ai-platform, app-platform, vm-workload) never re-derive names,
# tags or subnet IDs.

locals {
  # Default subnet layout, derived from the supplied address space so it adapts to
  # whatever range the environment uses instead of hard-coding 10.10.x.
  #
  # Built with a for-expression over the type-constrained subnet_plan variable, which
  # guarantees every entry has the same shape -- an object literal with per-entry
  # differences would not unify with the map(object) type of var.subnets.
  vnet_base = var.address_space[0]

  default_subnets = {
    for key, plan in var.subnet_plan : key => {
      name             = plan.name
      address_prefixes = [cidrsubnet(local.vnet_base, plan.newbits, plan.netnum)]

      service_endpoints                 = plan.service_endpoints
      private_endpoint_network_policies = plan.private_endpoint_network_policies
      default_outbound_access_enabled   = false

      create_network_security_group = plan.create_network_security_group
      security_rules                = []

      delegation     = plan.delegation
      route_table_id = null
      nat_gateway_id = null
    }
  }

  # An explicitly supplied map wins; an empty one means "use the derived layout".
  subnets_base = length(var.subnets) > 0 ? var.subnets : local.default_subnets

  # Route table and NAT gateway IDs, indexed by the subnet they attach to. flatten of
  # an empty list yields [], so these are safely {} when the caller creates none.
  subnet_route_table_ids = {
    for pair in flatten([
      for key, table in var.route_tables : [
        for subnet_key in table.subnet_keys : {
          subnet = subnet_key
          id     = module.route_table[key].id
        }
      ]
    ]) : pair.subnet => pair.id
  }

  subnet_nat_gateway_ids = {
    for pair in flatten([
      for key, gateway in var.nat_gateways : [
        for subnet_key in gateway.subnet_keys : {
          subnet = subnet_key
          id     = module.nat_gateway[key].id
        }
      ]
    ]) : pair.subnet => pair.id
  }

  # Fold the computed IDs into the subnet definitions. An ID set explicitly on the
  # subnet still wins, so a caller can point at a table this stack did not create.
  subnets = {
    for key, subnet in local.subnets_base : key => merge(subnet, {
      route_table_id = coalesce(subnet.route_table_id, try(local.subnet_route_table_ids[key], null))
      nat_gateway_id = coalesce(subnet.nat_gateway_id, try(local.subnet_nat_gateway_ids[key], null))
    })
  }
}

# Created before the network, because the subnets reference their IDs.
module "route_table" {
  source   = "../../modules/route-table"
  for_each = var.route_tables

  name                = "rt-${each.key}-${module.naming.suffix}"
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  bgp_route_propagation_enabled = each.value.bgp_route_propagation_enabled
  routes                        = each.value.routes
}

module "nat_gateway" {
  source   = "../../modules/nat-gateway"
  for_each = var.nat_gateways

  name                = "ng-${each.key}-${module.naming.suffix}"
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  zones                   = each.value.zones
  idle_timeout_in_minutes = each.value.idle_timeout_in_minutes
  public_ip_count         = each.value.public_ip_count
  public_ip_prefix_length = each.value.public_ip_prefix_length
}

module "naming" {
  source = "../../modules/naming"

  workload            = var.workload
  environment         = var.environment
  location            = var.location
  instance            = var.instance
  owner               = var.owner
  cost_center         = var.cost_center
  criticality         = var.criticality
  data_classification = var.data_classification
  extra_tags          = var.extra_tags
  repository          = var.repository
}

module "resource_group" {
  source = "../../modules/resource-group"

  name     = module.naming.names["resource_group"]
  location = module.naming.location
  tags     = module.naming.tags

  delete_lock_enabled = var.resource_group_delete_lock_enabled
}

module "log_analytics" {
  source = "../../modules/log-analytics"

  name                = module.naming.names["log_analytics_workspace"]
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  retention_in_days = var.log_retention_days
  daily_quota_gb    = var.log_daily_quota_gb

  application_insights_enabled = var.application_insights_enabled
  application_insights_name    = module.naming.names["application_insights"]
}

module "key_vault" {
  source = "../../modules/key-vault"

  name                = module.naming.names["key_vault"]
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  purge_protection_enabled   = var.key_vault_purge_protection_enabled
  soft_delete_retention_days = var.key_vault_soft_delete_retention_days

  network_acls_default_action = length(var.key_vault_allowed_ip_rules) > 0 ? "Deny" : "Allow"
  allowed_ip_rules            = var.key_vault_allowed_ip_rules

  grant_current_principal_admin = var.grant_current_principal_key_vault_admin

  role_assignments = {
    for index, principal_id in var.key_vault_admin_principal_ids :
    "admin-${index}" => {
      role_definition_name = "Key Vault Administrator"
      principal_id         = principal_id
    }
  }

  log_analytics_workspace_id = module.log_analytics.id
}

module "virtual_network" {
  source = "../../modules/virtual-network"

  name                = module.naming.names["virtual_network"]
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  address_space = var.address_space
  subnets       = local.subnets

  log_analytics_workspace_id = module.log_analytics.id
}

module "storage" {
  source = "../../modules/storage-account"
  count  = var.storage_enabled ? 1 : 0

  name                = module.naming.names["storage_account"]
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  account_replication_type = var.storage_replication_type
  containers               = var.storage_containers

  log_analytics_workspace_id = module.log_analytics.id
}

# Private DNS zones, resolved from friendly handles so stacks never hand-type
# privatelink zone names. Called with zones = [] it acts purely as the lookup table.
module "private_dns_names" {
  source = "../../modules/private-dns-zone"

  resource_group_name = module.resource_group.name
  zones               = []
}

module "private_dns" {
  source = "../../modules/private-dns-zone"

  resource_group_name = module.resource_group.name
  tags                = module.naming.tags

  zones = [
    for handle in var.private_dns_zones : module.private_dns_names.well_known_zones[handle]
  ]

  virtual_network_links = {
    (module.virtual_network.name) = {
      virtual_network_id = module.virtual_network.id
    }
  }
}

module "bastion" {
  source = "../../modules/bastion"
  count  = var.bastion_enabled ? 1 : 0

  name                = module.naming.names["bastion_host"]
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  subnet_id = module.virtual_network.subnet_ids["bastion"]
  sku       = var.bastion_sku
}

module "grafana" {
  source = "../../modules/managed-grafana"
  count  = var.grafana_enabled ? 1 : 0

  name                = "graf-${module.naming.suffix}"
  resource_group_name = module.resource_group.name
  location            = module.naming.location
  tags                = module.naming.tags

  sku                     = var.grafana_sku
  grafana_major_version   = var.grafana_major_version
  zone_redundancy_enabled = var.grafana_zone_redundancy_enabled

  # Without a Monitoring Reader grant Grafana renders empty panels and gives no clue
  # why, so the stack's own resource group is always included.
  monitor_reader_scopes = concat(
    [module.resource_group.id],
    var.grafana_monitor_reader_scopes,
  )

  grafana_admin_principal_ids  = var.grafana_admin_principal_ids
  grafana_viewer_principal_ids = var.grafana_viewer_principal_ids
}
