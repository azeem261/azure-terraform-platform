variable "name" {
  description = "Function app name. Forms part of the default hostname, so it must be globally unique."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the app in."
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

variable "service_plan_id" {
  description = "Existing plan to run on. When set, this module creates no plan. Use this to host several function apps on one plan."
  type        = string
  default     = null
}

variable "service_plan_name" {
  description = "Name for the plan this module creates. Defaults to asp- prefixed with the app name."
  type        = string
  default     = null
}

variable "hosting_plan" {
  description = <<-DESC
    Hosting model, which is the decision that shapes everything else:

      consumption  Y1. Scales to zero, pay per execution, cold starts, 10-minute
                   execution cap, no VNet integration.
      premium      EP1-EP3. Pre-warmed instances (no cold start), VNet integration,
                   unbounded execution time. The usual production choice.
      dedicated    B1/S1/P1v3. Runs on an App Service plan you already pay for; no
                   scale-to-zero, but predictable cost.
  DESC
  type        = string
  default     = "consumption"

  validation {
    condition     = contains(["consumption", "premium", "dedicated"], var.hosting_plan)
    error_message = "hosting_plan must be consumption, premium, or dedicated."
  }
}

variable "sku_name" {
  description = "Explicit plan SKU, overriding the one implied by hosting_plan. Y1 for consumption, EP1-EP3 for premium, B1/S1/P1v3 for dedicated."
  type        = string
  default     = null
}

variable "storage_account_name" {
  description = "Storage account the runtime uses for triggers, timers and state. Functions cannot run without one."
  type        = string
}

variable "storage_account_access_key" {
  description = "Access key for the runtime storage account. Leave null to use managed identity instead, which requires storage_uses_managed_identity."
  type        = string
  default     = null
  sensitive   = true
}

variable "storage_uses_managed_identity" {
  description = "Authenticate to the runtime storage account with the app's managed identity rather than a key. The identity needs Storage Blob Data Owner, Storage Queue Data Contributor and Storage Table Data Contributor on that account."
  type        = bool
  default     = false
}

variable "runtime" {
  description = "Function runtime. Set exactly one field, e.g. { python_version = \"3.12\" }, { node_version = \"20\" }, or { dotnet_version = \"8.0\", use_dotnet_isolated_runtime = true }."
  type = object({
    dotnet_version              = optional(string)
    use_dotnet_isolated_runtime = optional(bool)
    node_version                = optional(string)
    python_version              = optional(string)
    java_version                = optional(string)
    powershell_core_version     = optional(string)
    docker_image_name           = optional(string)
    docker_registry_url         = optional(string)
  })
  default = {
    dotnet_version              = "8.0"
    use_dotnet_isolated_runtime = true
  }
}

variable "functions_extension_version" {
  description = "Functions host version. Stay on ~4."
  type        = string
  default     = "~4"
}

variable "app_settings" {
  description = "Application settings. Reference secrets as @Microsoft.KeyVault(SecretUri=...) rather than inlining values."
  type        = map(string)
  default     = {}
}

variable "always_on" {
  description = "Keep the app warm. Must be false on the consumption plan, which Azure rejects it on."
  type        = bool
  default     = false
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
  description = "Subnet for regional VNet integration. Requires the premium or dedicated plan, and the subnet must be delegated to Microsoft.Web/serverFarms. Ignored on consumption, which does not support it."
  type        = string
  default     = null
}

variable "public_network_access_enabled" {
  description = "Allow public access to the app."
  type        = bool
  default     = true
}

variable "ip_restrictions" {
  description = "Inbound allow rules keyed by rule name. Set one of ip_address (CIDR), service_tag, or virtual_network_subnet_id. Adding any rule makes everything else implicitly denied."
  type = map(object({
    priority                  = number
    action                    = optional(string, "Allow")
    ip_address                = optional(string)
    service_tag               = optional(string)
    virtual_network_subnet_id = optional(string)
  }))
  default = {}
}

variable "application_insights_connection_string" {
  description = "App Insights connection string. Functions are close to unobservable without this, so it is worth wiring up."
  type        = string
  default     = null
  sensitive   = true
}

variable "pre_warmed_instance_count" {
  description = "Instances kept warm on the premium plan, which is how you avoid cold starts. Ignored elsewhere."
  type        = number
  default     = 1
}

variable "maximum_elastic_worker_count" {
  description = "Scale-out ceiling for elastic plans."
  type        = number
  default     = null
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream app logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
