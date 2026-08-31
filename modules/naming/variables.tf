variable "workload" {
  description = "Short workload / application name, e.g. \"payments\". Lowercase alphanumeric, keep it under 12 chars."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{2,12}$", var.workload))
    error_message = "workload must be 2-12 lowercase alphanumeric characters."
  }
}

variable "environment" {
  description = "Environment short code, e.g. dev, qa, uat, prod. Must appear in allowed_environments."
  type        = string

  validation {
    condition     = can(regex("^[a-z0-9]{2,8}$", var.environment))
    error_message = "environment must be 2-8 lowercase alphanumeric characters."
  }
}

variable "allowed_environments" {
  description = <<-DESC
    Environment codes this estate uses. The default covers the conventions most Azure
    estates land on, including qa, uat, staging and preprod.

    Override it to match whatever the project actually calls its environments -- the
    point of the check is to stop a typo ("prd", "prpd") creating a whole parallel
    set of resources, not to impose a naming scheme. Set it to [] to disable the check
    entirely.
  DESC
  type        = list(string)
  default     = ["dev", "qa", "test", "stg", "staging", "uat", "preprod", "prod", "sbx", "dr"]
}

variable "location" {
  description = "Azure region long name, e.g. \"westeurope\". Used to derive the region short code in names."
  type        = string
}

variable "instance" {
  description = "Instance number to disambiguate duplicate stacks in one region, e.g. \"001\". Set to \"\" to omit."
  type        = string
  default     = "001"
}

variable "region_short_override" {
  description = "Override the derived region short code. Set this when using a region absent from the built-in lookup table."
  type        = string
  default     = null
}

variable "extra_tags" {
  description = "Additional tags merged on top of (and able to override) the generated default tags."
  type        = map(string)
  default     = {}
}

variable "cost_center" {
  description = "Cost center / chargeback code emitted as a tag. Omitted from tags when null."
  type        = string
  default     = null
}

variable "owner" {
  description = "Team or individual accountable for the resources, emitted as a tag. Omitted when null."
  type        = string
  default     = null
}

variable "criticality" {
  description = "Business criticality tag: low, medium, high, or mission-critical."
  type        = string
  default     = "medium"
}

variable "data_classification" {
  description = "Data classification tag: public, internal, confidential, or restricted."
  type        = string
  default     = "internal"
}

variable "repository" {
  description = "Name of the git repository managing these resources, emitted as a tag. Change this if you rename the repo, so the tag keeps pointing at where the code actually lives."
  type        = string
  default     = "azureTerraform"
}
