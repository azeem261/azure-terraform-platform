variable "assignments" {
  description = <<-DESC
    Role assignments to create, keyed by a stable logical name. Keep the keys stable:
    renaming a key destroys and recreates the assignment.

    Supply exactly one of role_definition_name (friendly name, e.g. "Contributor") or
    role_definition_id (full definition resource ID, needed for custom roles).

    Setting principal_type is strongly recommended -- without it Terraform must look
    the principal up in Entra ID, which fails for a brand-new service principal that
    has not finished replicating, producing the classic
    "PrincipalNotFound" error on first apply.
  DESC
  type = map(object({
    scope                            = string
    principal_id                     = string
    role_definition_name             = optional(string)
    role_definition_id               = optional(string)
    principal_type                   = optional(string)
    description                      = optional(string)
    condition                        = optional(string)
    condition_version                = optional(string)
    skip_service_principal_aad_check = optional(bool)
  }))
  default = {}

  validation {
    condition = alltrue([
      for key, assignment in var.assignments :
      (assignment.role_definition_name != null) != (assignment.role_definition_id != null)
    ])
    error_message = "Each assignment must set exactly one of role_definition_name or role_definition_id."
  }

  validation {
    condition = alltrue([
      for key, assignment in var.assignments :
      assignment.principal_type == null || contains(["User", "Group", "ServicePrincipal"], assignment.principal_type)
    ])
    error_message = "principal_type must be User, Group, or ServicePrincipal when set."
  }
}
