output "names" {
  description = "Map of resource-type key to a convention-compliant Azure resource name, e.g. names[\"resource_group\"] => \"rg-payments-dev-weu-001\"."
  value       = local.names
}

output "tags" {
  description = "Merged default tag map to apply to every resource in the stack."
  value       = local.tags
}

output "suffix" {
  description = "Dashed name suffix shared by all resources, e.g. \"payments-dev-weu-001\". Use it to name resource types absent from the names map."
  value       = local.suffix
}

output "suffix_compact" {
  description = "Dash-free lowercase suffix for resources that forbid dashes, e.g. \"paymentsdevweu001\"."
  value       = local.suffix_compact
}

output "region_short" {
  description = "Short code derived from the Azure region, e.g. \"weu\" for westeurope."
  value       = local.region_short
}

output "location" {
  description = "Normalised Azure region name (lowercased, spaces removed) to pass to every other module."
  value       = local.location_key
}

output "environment" {
  description = "Environment short code, echoed for convenience so callers pass one object downstream."
  value       = var.environment
}
