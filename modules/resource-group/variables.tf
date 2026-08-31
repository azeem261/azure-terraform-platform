variable "name" {
  description = "Resource group name."
  type        = string
}

variable "location" {
  description = "Azure region for the resource group."
  type        = string
}

variable "tags" {
  description = "Tags applied to the resource group."
  type        = map(string)
  default     = {}
}

variable "delete_lock_enabled" {
  description = "Place a CanNotDelete management lock on the resource group. Recommended for prod; blocks `terraform destroy` until removed."
  type        = bool
  default     = false
}

variable "delete_lock_notes" {
  description = "Note stored on the management lock explaining who to contact to remove it."
  type        = string
  default     = "Managed by Terraform. Remove this lock deliberately before destroying the resource group."
}
