variable "environment_name" {
  description = "Container Apps environment name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the environment and apps in."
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

variable "log_analytics_workspace_id" {
  description = "Workspace the environment ships container logs to. Strongly recommended: without it container stdout is not retained anywhere."
  type        = string
  default     = null
}

variable "infrastructure_subnet_id" {
  description = "Subnet the environment injects into. Needs a minimum size of /23 for workload profile environments. Leave null for a fully managed public environment."
  type        = string
  default     = null
}

variable "internal_load_balancer_enabled" {
  description = "Expose apps only on an internal IP inside the VNet. Requires infrastructure_subnet_id."
  type        = bool
  default     = false
}

variable "zone_redundancy_enabled" {
  description = "Spread the environment across availability zones. Requires infrastructure_subnet_id."
  type        = bool
  default     = false
}

variable "workload_profiles" {
  description = "Dedicated workload profiles keyed by profile name, e.g. { compute = { workload_profile_type = \"D4\", minimum_count = 1, maximum_count = 3 } }. Leave empty to use the Consumption profile only."
  type = map(object({
    workload_profile_type = string
    minimum_count         = optional(number, 0)
    maximum_count         = optional(number, 3)
  }))
  default = {}
}

variable "apps" {
  description = <<-DESC
    Container apps to create, keyed by app name.

    Ingress: set ingress_enabled with a target_port to publish the app. external_enabled
    controls whether it is reachable from outside the environment.

    Registry: for ACR, set registry_server plus registry_identity. Use "System" for the
    app system-assigned identity, or a user-assigned identity resource ID. The identity
    needs AcrPull on the registry -- create that with the role-assignment module.

    Scaling: min_replicas 0 lets the app scale to zero, which is the main cost advantage
    of Container Apps, at the price of cold starts on the first request.
  DESC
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

variable "secrets" {
  description = "Environment-wide secret values made available to every app, keyed by secret name. Referenced from an app via secret_env, whose values are secret names, not literals."
  type        = map(string)
  default     = {}
  sensitive   = true
}
