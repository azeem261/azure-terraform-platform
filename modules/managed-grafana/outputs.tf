output "id" {
  description = "Managed Grafana workspace resource ID."
  value       = azurerm_dashboard_grafana.this.id
}

output "name" {
  description = "Workspace name."
  value       = azurerm_dashboard_grafana.this.name
}

output "endpoint" {
  description = "Grafana URL. Open this to reach the dashboards."
  value       = azurerm_dashboard_grafana.this.endpoint
}

output "grafana_version" {
  description = "Exact Grafana version Azure provisioned."
  value       = azurerm_dashboard_grafana.this.grafana_version
}

output "identity_principal_id" {
  description = "Principal ID of the workspace identity. This is what needs read access to any data source you want to chart."
  value       = try(azurerm_dashboard_grafana.this.identity[0].principal_id, null)
}

output "outbound_ips" {
  description = "Fixed outbound IPs, populated only when deterministic_outbound_ip_enabled is true. Allow-list these on a firewalled data source."
  value       = azurerm_dashboard_grafana.this.outbound_ip
}
