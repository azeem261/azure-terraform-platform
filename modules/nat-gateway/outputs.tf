output "id" {
  description = "NAT gateway resource ID. Pass this to a subnet's nat_gateway_id."
  value       = azurerm_nat_gateway.this.id
}

output "name" {
  description = "NAT gateway name."
  value       = azurerm_nat_gateway.this.name
}

output "public_ip_addresses" {
  description = "Egress IP addresses. These are what a downstream partner or firewall allow-lists."
  value       = [for ip in azurerm_public_ip.this : ip.ip_address]
}

output "public_ip_prefix" {
  description = "Egress CIDR when a prefix was allocated, otherwise null."
  value       = try(azurerm_public_ip_prefix.this[0].ip_prefix, null)
}

output "total_snat_ports" {
  description = "Approximate SNAT ports available (64,512 per public IP). Compare against your peak concurrent outbound connections."
  value       = local.use_prefix ? pow(2, 32 - var.public_ip_prefix_length) * 64512 : var.public_ip_count * 64512
}
