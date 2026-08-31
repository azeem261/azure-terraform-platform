output "namespace_id" {
  description = "Event Hubs namespace resource ID."
  value       = azurerm_eventhub_namespace.this.id
}

output "namespace_name" {
  description = "Namespace name."
  value       = azurerm_eventhub_namespace.this.name
}

output "namespace_fqdn" {
  description = "Fully qualified namespace, e.g. evhns-payments-dev-weu.servicebus.windows.net. This is the bootstrap server for Kafka-protocol clients."
  value       = "${azurerm_eventhub_namespace.this.name}.servicebus.windows.net"
}

output "identity_principal_id" {
  description = "Principal ID of the namespace system-assigned identity, or null."
  value       = try(azurerm_eventhub_namespace.this.identity[0].principal_id, null)
}

output "event_hub_ids" {
  description = "Map of hub name to resource ID."
  value       = { for name, hub in azurerm_eventhub.this : name => hub.id }
}

output "consumer_group_keys" {
  description = "Keys (hub/group) of the consumer groups created by this module."
  value       = keys(azurerm_eventhub_consumer_group.this)
}

output "authorization_rule_connection_strings" {
  description = "Map of namespace authorization rule name to its primary connection string. Sensitive."
  value       = { for name, rule in azurerm_eventhub_namespace_authorization_rule.this : name => rule.primary_connection_string }
  sensitive   = true
}
