variable "name" {
  description = "Web app name. Forms part of the default hostname, so it must be globally unique."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the plan and app in."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "service_plan_name" {
  description = "App Service plan name. Defaults to asp- prefixed with the app name."
  type        = string
  default     = null
}

variable "service_plan_id" {
  description = "Existing plan to deploy into. When set, this module creates no plan of its own, which is how you host several apps on one plan."
  type        = string
  default     = null
}

variable "sku_name" {
  description = "Plan SKU. B1 for dev, P1v3 or above for production. Slots, VNet integration and zone redundancy need Standard or Premium."
  type        = string
  default     = "B1"
}

variable "worker_count" {
  description = "Number of plan instances."
  type        = number
  default     = 1
}

variable "zone_balancing_enabled" {
  description = "Spread instances across availability zones. Premium v2/v3 only, and worker_count must be at least 2 (and a multiple of the zone count)."
  type        = bool
  default     = false
}

variable "runtime" {
  description = "Application runtime as a single object. Set exactly one of the fields, e.g. { dotnet_version = \"8.0\" }, { node_version = \"20-lts\" }, { python_version = \"3.12\" }, or { docker_image_name = \"myapp:1.0\", docker_registry_url = \"https://crx.azurecr.io\" }."
  type = object({
    dotnet_version      = optional(string)
    node_version        = optional(string)
    python_version      = optional(string)
    java_version        = optional(string)
    php_version         = optional(string)
    go_version          = optional(string)
    docker_image_name   = optional(string)
    docker_registry_url = optional(string)
  })
  default = {
    dotnet_version = "8.0"
  }
}

variable "always_on" {
  description = "Keep the app warm. Not supported on Free or Basic B1 shared-compute tiers, where it must be false."
  type        = bool
  default     = true
}

variable "health_check_path" {
  description = "Path Azure polls for instance health, e.g. /healthz. Unhealthy instances are removed from rotation, so this is the cheapest reliability win available."
  type        = string
  default     = null
}

variable "https_only" {
  description = "Redirect all HTTP traffic to HTTPS."
  type        = bool
  default     = true
}

variable "minimum_tls_version" {
  description = "Minimum TLS version accepted."
  type        = string
  default     = "1.2"
}

variable "app_settings" {
  description = "Application settings. Reference secrets as @Microsoft.KeyVault(SecretUri=...) rather than pasting values here."
  type        = map(string)
  default     = {}
}

variable "connection_strings" {
  description = "Connection strings keyed by name. type is one of SQLAzure, SQLServer, PostgreSQL, MySQL, Custom, and others."
  type = map(object({
    type  = string
    value = string
  }))
  default   = {}
  sensitive = true
}

variable "identity_type" {
  description = "Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type includes UserAssigned."
  type        = list(string)
  default     = []
}

variable "vnet_integration_subnet_id" {
  description = "Subnet for regional VNet integration. The subnet needs a delegation to Microsoft.Web/serverFarms and must be empty of other resources."
  type        = string
  default     = null
}

variable "public_network_access_enabled" {
  description = "Allow public access to the app. Set false when fronting the app with a private endpoint or Application Gateway."
  type        = bool
  default     = true
}

variable "ip_restrictions" {
  description = "Inbound allow rules, keyed by rule name. Set one of ip_address (CIDR), service_tag, or virtual_network_subnet_id. Adding any rule makes everything else implicitly denied."
  type = map(object({
    priority                  = number
    action                    = optional(string, "Allow")
    ip_address                = optional(string)
    service_tag               = optional(string)
    virtual_network_subnet_id = optional(string)
  }))
  default = {}
}

variable "staging_slot_enabled" {
  description = "Create a staging deployment slot for swap-based releases. Requires Standard tier or above."
  type        = bool
  default     = false
}

variable "application_insights_connection_string" {
  description = "App Insights connection string. When set, the module wires up the standard telemetry app settings for you."
  type        = string
  default     = null
  sensitive   = true
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream app logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
