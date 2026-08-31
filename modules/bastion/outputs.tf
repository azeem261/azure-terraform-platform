output "id" {
  description = "Bastion host resource ID."
  value       = azurerm_bastion_host.this.id
}

output "name" {
  description = "Bastion host name."
  value       = azurerm_bastion_host.this.name
}

output "dns_name" {
  description = "FQDN of the bastion host."
  value       = azurerm_bastion_host.this.dns_name
}

output "public_ip_address" {
  description = "Public IP address fronting the bastion host."
  value       = azurerm_public_ip.this.ip_address
}
