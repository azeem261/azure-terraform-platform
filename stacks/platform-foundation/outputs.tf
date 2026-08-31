# Everything an add-on stack needs. Pass these straight into aks-platform,
# ai-platform, app-platform or vm-workload.

output "naming" {
  description = "Object with names, tags, suffix and location from the naming module. Add-on stacks take this whole object so names stay consistent."
  value = {
    names          = module.naming.names
    tags           = module.naming.tags
    suffix         = module.naming.suffix
    suffix_compact = module.naming.suffix_compact
    region_short   = module.naming.region_short
    location       = module.naming.location
    environment    = module.naming.environment
  }
}

output "resource_group_name" {
  description = "Resource group holding the foundation."
  value       = module.resource_group.name
}

output "resource_group_id" {
  description = "Resource group ID, useful as an RBAC scope."
  value       = module.resource_group.id
}

output "location" {
  description = "Normalised region name."
  value       = module.naming.location
}

output "tags" {
  description = "Standard tag map for the workload."
  value       = module.naming.tags
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace ID. Pass to every module that accepts one."
  value       = module.log_analytics.id
}

output "application_insights_connection_string" {
  description = "App Insights connection string, or null when disabled. Sensitive."
  value       = module.log_analytics.application_insights_connection_string
  sensitive   = true
}

output "application_insights_id" {
  description = "App Insights component ID, or null when disabled."
  value       = module.log_analytics.application_insights_id
}

output "key_vault_id" {
  description = "Key Vault resource ID."
  value       = module.key_vault.id
}

output "key_vault_uri" {
  description = "Key Vault data-plane URI."
  value       = module.key_vault.vault_uri
}

output "virtual_network_id" {
  description = "VNet resource ID."
  value       = module.virtual_network.id
}

output "virtual_network_name" {
  description = "VNet name."
  value       = module.virtual_network.name
}

output "subnet_ids" {
  description = "Map of subnet logical key to subnet ID, e.g. subnet_ids[\"aks\"]."
  value       = module.virtual_network.subnet_ids
}

output "storage_account_id" {
  description = "Workload storage account ID, or null when storage_enabled is false."
  value       = try(module.storage[0].id, null)
}

output "storage_account_name" {
  description = "Workload storage account name, or null when disabled."
  value       = try(module.storage[0].name, null)
}

output "private_dns_zone_ids" {
  description = "Map of created privatelink zone name to zone ID. Feed the relevant entry into a private endpoint."
  value       = module.private_dns.zone_ids
}

output "well_known_private_dns_zones" {
  description = "Lookup of friendly service handle to official privatelink zone name, so callers never hand-type them."
  value       = module.private_dns_names.well_known_zones
}

output "bastion_dns_name" {
  description = "Bastion host FQDN, or null when Bastion is disabled."
  value       = try(module.bastion[0].dns_name, null)
}

output "route_table_ids" {
  description = "Map of logical route table name to resource ID."
  value       = { for key, table in module.route_table : key => table.id }
}

output "nat_gateway_egress_ips" {
  description = "Map of logical NAT gateway name to its egress public IP addresses. These are what a downstream partner or firewall allow-lists."
  value       = { for key, gateway in module.nat_gateway : key => gateway.public_ip_addresses }
}

output "nat_gateway_egress_prefixes" {
  description = "Map of logical NAT gateway name to its egress CIDR, where a prefix was allocated instead of individual IPs."
  value       = { for key, gateway in module.nat_gateway : key => gateway.public_ip_prefix }
}

output "grafana_endpoint" {
  description = "Managed Grafana URL, or null when disabled. Note that Azure Contributor does not grant access to the dashboards; a Grafana role does."
  value       = try(module.grafana[0].endpoint, null)
}

output "grafana_identity_principal_id" {
  description = "Principal ID of the Grafana workspace identity, or null. Grant this Monitoring Reader on anything else you want to chart."
  value       = try(module.grafana[0].identity_principal_id, null)
}
