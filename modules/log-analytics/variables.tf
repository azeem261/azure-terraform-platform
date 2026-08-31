variable "name" {
  description = "Log Analytics workspace name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the workspace in."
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

variable "sku" {
  description = "Workspace SKU. PerGB2018 is the only SKU available for new workspaces."
  type        = string
  default     = "PerGB2018"
}

variable "retention_in_days" {
  description = "Log retention in days (30-730). 30 is free-tier; raise it for prod audit requirements."
  type        = number
  default     = 30

  validation {
    condition     = var.retention_in_days >= 30 && var.retention_in_days <= 730
    error_message = "retention_in_days must be between 30 and 730."
  }
}

variable "daily_quota_gb" {
  description = "Daily ingestion cap in GB, a hard stop on runaway log spend. -1 means unlimited."
  type        = number
  default     = -1
}

variable "internet_ingestion_enabled" {
  description = "Allow log ingestion over the public internet. Disable when all agents reach the workspace over Private Link."
  type        = bool
  default     = true
}

variable "internet_query_enabled" {
  description = "Allow queries over the public internet."
  type        = bool
  default     = true
}

variable "application_insights_enabled" {
  description = "Create a workspace-based Application Insights component alongside the workspace."
  type        = bool
  default     = false
}

variable "application_insights_name" {
  description = "Name for the Application Insights component. Required when application_insights_enabled is true."
  type        = string
  default     = null
}

variable "application_insights_type" {
  description = "Application Insights application type, e.g. web, java, other."
  type        = string
  default     = "web"
}
