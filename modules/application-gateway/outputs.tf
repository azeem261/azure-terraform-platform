output "id" {
  description = "Application Gateway resource ID."
  value       = azurerm_application_gateway.this.id
}

output "name" {
  description = "Application Gateway name."
  value       = azurerm_application_gateway.this.name
}

output "public_ip_address" {
  description = "Public IP address of the gateway. Point your DNS records here."
  value       = azurerm_public_ip.this.ip_address
}

output "backend_address_pool_ids" {
  description = "Map of site key to backend pool ID. Pass these to a scale set so instances register themselves."
  value       = { for pool in azurerm_application_gateway.this.backend_address_pool : replace(pool.name, "pool-", "") => pool.id }
}

output "waf_policy_id" {
  description = "WAF policy resource ID, or null when WAF is not enabled."
  value       = try(azurerm_web_application_firewall_policy.this[0].id, null)
}
