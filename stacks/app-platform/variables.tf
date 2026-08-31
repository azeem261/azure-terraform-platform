variable "foundation" {
  description = "Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root."
  type = object({
    resource_group_name                    = string
    location                               = string
    tags                                   = map(string)
    names                                  = map(string)
    subnet_ids                             = map(string)
    log_analytics_workspace_id             = optional(string)
    key_vault_id                           = optional(string)
    application_insights_connection_string = optional(string)
    storage_account_name                   = optional(string)
    storage_account_id                     = optional(string)
  })
}

variable "app_service_enabled" {
  description = "Deploy an App Service plan and Linux web app. Choose this over Container Apps when you want the simplest managed hosting for a single app."
  type        = bool
  default     = false
}

variable "app_service_sku" {
  description = "App Service plan SKU. B1 for dev; P1v3 or above for production, which is also the floor for slots and zone balancing."
  type        = string
  default     = "B1"
}

variable "app_service_runtime" {
  description = "Runtime for the web app. Set exactly one field, e.g. { node_version = \"20-lts\" }."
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

variable "app_service_app_settings" {
  description = "App settings for the web app. Reference Key Vault secrets as @Microsoft.KeyVault(SecretUri=...) rather than inlining values."
  type        = map(string)
  default     = {}
}

variable "app_service_health_check_path" {
  description = "Health probe path, e.g. /healthz. Unhealthy instances get pulled from rotation, so this is cheap reliability."
  type        = string
  default     = null
}

variable "app_service_staging_slot_enabled" {
  description = "Create a staging slot for swap-based deploys. Requires Standard tier or above."
  type        = bool
  default     = false
}

variable "app_service_vnet_integration_enabled" {
  description = "Integrate the app with the apps subnet, so it can reach private endpoints and VNet resources."
  type        = bool
  default     = true
}

variable "container_apps_enabled" {
  description = "Deploy a Container Apps environment and apps. Choose this over App Service when you want scale-to-zero, revisions, or several services sharing an environment."
  type        = bool
  default     = false
}

variable "container_apps" {
  description = "Container apps keyed by app name. See the container-apps module for the full field list."
  type = map(object({
    image  = string
    cpu    = optional(number, 0.5)
    memory = optional(string, "1Gi")

    revision_mode = optional(string, "Single")
    min_replicas  = optional(number, 0)
    max_replicas  = optional(number, 10)

    env              = optional(map(string), {})
    secret_env       = optional(map(string), {})
    command          = optional(list(string))
    args             = optional(list(string))
    workload_profile = optional(string)

    ingress_enabled          = optional(bool, true)
    external_enabled         = optional(bool, true)
    target_port              = optional(number, 8080)
    transport                = optional(string, "auto")
    allow_insecure           = optional(bool, false)
    http_concurrent_requests = optional(number)

    identity_type = optional(string, "SystemAssigned")
    identity_ids  = optional(list(string), [])

    registry_server   = optional(string)
    registry_identity = optional(string, "System")

    liveness_probe_path  = optional(string)
    readiness_probe_path = optional(string)
  }))
  default = {}
}

variable "container_apps_internal_only" {
  description = "Give the Container Apps environment an internal load balancer only, so apps are reachable from the VNet but not the internet. Front it with Application Gateway to publish."
  type        = bool
  default     = false
}

variable "container_apps_secrets" {
  description = "Secret values available to the container apps, keyed by secret name. Reference them from an app via secret_env."
  type        = map(string)
  default     = {}
  sensitive   = true
}

variable "application_gateway_enabled" {
  description = "Deploy an Application Gateway in the appgw subnet to front your apps with WAF and TLS termination."
  type        = bool
  default     = false
}

variable "application_gateway_sites" {
  description = "Sites published through the gateway, keyed by logical name. See the application-gateway module for the full field list. Leave empty to have the stack publish the app it created."
  type = map(object({
    priority = number

    host_names           = optional(list(string), [])
    frontend_port        = optional(number, 80)
    frontend_https       = optional(bool, false)
    use_private_frontend = optional(bool, false)

    backend_fqdns        = optional(list(string), [])
    backend_ip_addresses = optional(list(string), [])
    backend_port         = optional(number, 80)
    backend_protocol     = optional(string, "Http")

    probe_path                  = optional(string, "/")
    probe_status_codes          = optional(list(string), ["200-399"])
    pick_host_name_from_backend = optional(bool, true)

    cookie_based_affinity = optional(string, "Disabled")
    request_timeout       = optional(number, 30)

    ssl_certificate_key_vault_secret_id = optional(string)
    redirect_http_to_https              = optional(bool, false)
  }))
  default = {}
}

variable "application_gateway_waf_mode" {
  description = "WAF mode: Detection or Prevention. Start in Detection and review the logs before enforcing."
  type        = string
  default     = "Detection"
}

variable "function_app_enabled" {
  description = "Deploy a Linux function app. Requires a storage account for the runtime, which the foundation provides."
  type        = bool
  default     = false
}

variable "function_app_hosting_plan" {
  description = "consumption (scales to zero, cold starts, no VNet integration), premium (pre-warmed, VNet integration, no execution cap), or dedicated (runs on an App Service plan you already pay for)."
  type        = string
  default     = "consumption"
}

variable "function_app_runtime" {
  description = "Function runtime. Set exactly one field, e.g. { python_version = \"3.12\" } or { node_version = \"20\" }."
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

variable "function_app_settings" {
  description = "Application settings for the function app. Reference secrets as @Microsoft.KeyVault(SecretUri=...)."
  type        = map(string)
  default     = {}
}

variable "function_app_storage_account_name" {
  description = "Runtime storage account name. Defaults to the foundation's workload storage account."
  type        = string
  default     = null
}

variable "function_app_storage_uses_managed_identity" {
  description = "Authenticate to the runtime storage account with managed identity rather than a key. The identity then needs Storage Blob Data Owner plus Queue and Table Data Contributor; Blob alone leaves timer triggers silently broken."
  type        = bool
  default     = false
}

variable "function_app_vnet_integration_enabled" {
  description = "Integrate the function app with the apps subnet. Requires the premium or dedicated plan; ignored on consumption."
  type        = bool
  default     = false
}
