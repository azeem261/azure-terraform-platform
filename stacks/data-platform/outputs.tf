output "postgresql_fqdn" {
  description = "PostgreSQL server FQDN, or null when disabled. Use as the connection host."
  value       = try(module.postgresql[0].fqdn, null)
}

output "postgresql_administrator_login" {
  description = "PostgreSQL administrator username, or null."
  value       = try(module.postgresql[0].administrator_login, null)
}

output "postgresql_password_secret_id" {
  description = "Key Vault secret ID holding the generated PostgreSQL password, or null. Retrieve it with: az keyvault secret show --id <this>."
  value       = try(module.postgresql[0].administrator_password_secret_id, null)
}

output "postgresql_database_names" {
  description = "Databases created on the server."
  value       = try(module.postgresql[0].database_names, [])
}

output "cosmosdb_endpoint" {
  description = "Cosmos DB account endpoint, or null when disabled."
  value       = try(module.cosmosdb[0].endpoint, null)
}

output "cosmosdb_id" {
  description = "Cosmos DB account resource ID, or null."
  value       = try(module.cosmosdb[0].id, null)
}

output "eventhub_namespace_fqdn" {
  description = "Event Hubs namespace FQDN, or null when disabled. This is the bootstrap server for Kafka-protocol clients."
  value       = try(module.eventhub[0].namespace_fqdn, null)
}

output "event_hub_ids" {
  description = "Map of event hub name to resource ID."
  value       = try(module.eventhub[0].event_hub_ids, {})
}

output "private_endpoint_ip_addresses" {
  description = "Map of private endpoint key to the private IP assigned to it."
  value       = { for key, endpoint in module.private_endpoint : key => endpoint.private_ip_address }
}

output "service_bus_endpoint" {
  description = "Service Bus namespace endpoint, or null when disabled. Clients using Entra ID need only this."
  value       = try(module.service_bus[0].endpoint, null)
}

output "service_bus_queue_ids" {
  description = "Map of Service Bus queue name to resource ID."
  value       = try(module.service_bus[0].queue_ids, {})
}

output "service_bus_topic_ids" {
  description = "Map of Service Bus topic name to resource ID."
  value       = try(module.service_bus[0].topic_ids, {})
}

output "redis_hostname" {
  description = "Redis hostname, or null when disabled. Connect on the SSL port with TLS."
  value       = try(module.redis[0].hostname, null)
}

output "redis_ssl_port" {
  description = "Redis TLS port, or null when disabled."
  value       = try(module.redis[0].ssl_port, null)
}
