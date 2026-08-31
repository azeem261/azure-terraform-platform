variable "name" {
  description = "User-assigned managed identity name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the identity in."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tags" {
  description = "Tags applied to the identity."
  type        = map(string)
  default     = {}
}

variable "role_assignments" {
  description = "Roles granted to this identity, keyed by a logical name. Each entry needs a scope and a role, e.g. { acr_pull = { scope = \"<acr-id>\", role_definition_name = \"AcrPull\" } }."
  type = map(object({
    scope                = string
    role_definition_name = string
  }))
  default = {}
}

variable "federated_credentials" {
  description = "Workload identity federation credentials, keyed by logical name. For AKS workload identity, issuer is the cluster OIDC issuer URL and subject is system:serviceaccount:NAMESPACE:SERVICEACCOUNT. For GitHub Actions, issuer is https://token.actions.githubusercontent.com."
  type = map(object({
    issuer   = string
    subject  = string
    audience = optional(list(string), ["api://AzureADTokenExchange"])
  }))
  default = {}
}
