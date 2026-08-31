variable "name" {
  description = "Managed Grafana workspace name. Forms part of the endpoint hostname, so it must be unique within the region."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the workspace in."
  type        = string
}

variable "location" {
  description = "Azure region. Managed Grafana is not available in every region; check before picking one."
  type        = string
}

variable "tags" {
  description = "Tags applied to the workspace."
  type        = map(string)
  default     = {}
}

variable "grafana_major_version" {
  description = "Grafana major version, e.g. \"11\". Upgrading in place is supported, but plugins and dashboards can behave differently across majors, so move deliberately."
  type        = string
  default     = "11"
}

variable "sku" {
  description = "Workspace SKU: Standard or Essential. Essential is cheaper but has no SLA, no zone redundancy and no API keys, so it suits a sandbox rather than a shared observability plane."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Standard", "Essential"], var.sku)
    error_message = "sku must be Standard or Essential."
  }
}

variable "zone_redundancy_enabled" {
  description = "Spread the workspace across availability zones. Standard SKU only, and it cannot be changed after creation."
  type        = bool
  default     = false
}

variable "public_network_access_enabled" {
  description = "Allow access from public endpoints. Set false only when you have a private endpoint, or nobody will be able to open the dashboards."
  type        = bool
  default     = true
}

variable "api_key_enabled" {
  description = "Allow Grafana API keys. Useful for provisioning dashboards from CI; it is also a long-lived credential, so leave it off unless something needs it."
  type        = bool
  default     = false
}

variable "deterministic_outbound_ip_enabled" {
  description = "Give the workspace a fixed set of outbound IPs, exposed as the outbound_ips output. Needed when a data source sits behind a firewall that must allow-list Grafana."
  type        = bool
  default     = false
}

variable "identity_type" {
  description = "Managed identity type: SystemAssigned, UserAssigned, or SystemAssigned+UserAssigned. The identity is how Grafana reads Azure Monitor, so it needs a Monitoring Reader grant."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type includes UserAssigned."
  type        = list(string)
  default     = []
}

variable "azure_monitor_workspace_ids" {
  description = "Azure Monitor workspace IDs (Prometheus metrics) to integrate as data sources. This is for managed Prometheus; Log Analytics is reached through the monitor_reader_scopes grant instead."
  type        = list(string)
  default     = []
}

variable "monitor_reader_scopes" {
  description = <<-DESC
    Scopes to grant the workspace identity Monitoring Reader on, e.g. the subscription
    ID or a list of resource group IDs.

    Without at least one of these, Grafana provisions successfully and then shows no
    data, because its identity cannot read any metrics. That failure looks like a
    Grafana problem and is actually an RBAC one, which is why it is a first-class input
    here rather than something you remember to add later.
  DESC
  type        = list(string)
  default     = []
}

variable "grafana_admin_principal_ids" {
  description = "Principals granted Grafana Admin on the workspace: full dashboard and data source management. Use your platform team group."
  type        = list(string)
  default     = []
}

variable "grafana_editor_principal_ids" {
  description = "Principals granted Grafana Editor: can create and edit dashboards but not manage data sources."
  type        = list(string)
  default     = []
}

variable "grafana_viewer_principal_ids" {
  description = "Principals granted Grafana Viewer: read-only. This is the right role for most of the team."
  type        = list(string)
  default     = []
}

variable "smtp" {
  description = "SMTP settings so Grafana can send alert emails. Leave null to disable email alerting. The password is stored in the workspace configuration, so source it from Key Vault rather than committing it."
  type = object({
    host             = string
    from_address     = string
    user             = string
    password         = string
    from_name        = optional(string, "Azure Managed Grafana")
    start_tls_policy = optional(string, "OpportunisticStartTLS")

    verification_skip_enabled = optional(bool, false)
  })
  default   = null
  sensitive = true
}
