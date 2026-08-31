output "namespace_id" {
  description = "Service Bus namespace resource ID."
  value       = azurerm_servicebus_namespace.this.id
}

output "namespace_name" {
  description = "Namespace name."
  value       = azurerm_servicebus_namespace.this.name
}

output "endpoint" {
  description = "Namespace endpoint. Clients using Entra ID need only this, not a connection string."
  value       = azurerm_servicebus_namespace.this.endpoint
}

output "identity_principal_id" {
  description = "Principal ID of the namespace system-assigned identity, or null."
  value       = try(azurerm_servicebus_namespace.this.identity[0].principal_id, null)
}

output "primary_connection_string" {
  description = "Namespace primary connection string. Sensitive, and unusable when local_auth_enabled is false. Prefer Entra ID."
  value       = azurerm_servicebus_namespace.this.default_primary_connection_string
  sensitive   = true
}

output "queue_ids" {
  description = "Map of queue name to resource ID."
  value       = { for name, queue in azurerm_servicebus_queue.this : name => queue.id }
}

output "topic_ids" {
  description = "Map of topic name to resource ID."
  value       = { for name, topic in azurerm_servicebus_topic.this : name => topic.id }
}

output "subscription_keys" {
  description = "Keys (topic/subscription) of the subscriptions created."
  value       = keys(azurerm_servicebus_subscription.this)
}
