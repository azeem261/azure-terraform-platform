variable "name" {
  description = "PostgreSQL flexible server name. Globally unique, lowercase."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the server in."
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

variable "postgresql_version" {
  description = "Major version as a string, e.g. \"16\". Major version upgrades are one-way."
  type        = string
  default     = "16"
}

variable "sku_name" {
  description = "Compute SKU, e.g. B_Standard_B1ms for dev, GP_Standard_D2ds_v5 for general purpose, MO_Standard_E2ds_v5 for memory optimised. Burstable (B_) tiers do not support high availability or read replicas."
  type        = string
  default     = "B_Standard_B1ms"
}

variable "storage_mb" {
  description = "Storage in MB. Valid values step through 32768, 65536, 131072, 262144 and up. Storage can grow but never shrink."
  type        = number
  default     = 32768
}

variable "storage_tier" {
  description = "IOPS tier, e.g. P4, P6, P10. Leave null to take the default for the storage size."
  type        = string
  default     = null
}

variable "auto_grow_enabled" {
  description = "Let Azure grow storage automatically before it fills. Worth enabling: a full disk takes the server read-only."
  type        = bool
  default     = true
}

variable "zone" {
  description = "Availability zone for the primary, e.g. \"1\". Leave null to let Azure choose."
  type        = string
  default     = null
}

variable "high_availability_mode" {
  description = "High availability: ZoneRedundant, SameZone, or null for none. Not supported on Burstable SKUs, and roughly doubles compute cost."
  type        = string
  default     = null

  validation {
    condition     = var.high_availability_mode == null || contains(["ZoneRedundant", "SameZone"], var.high_availability_mode)
    error_message = "high_availability_mode must be ZoneRedundant, SameZone, or null."
  }
}

variable "standby_availability_zone" {
  description = "Zone for the standby replica when high_availability_mode is ZoneRedundant."
  type        = string
  default     = null
}

variable "administrator_login" {
  description = "Administrator username. Cannot be azure_superuser, azure_pg_admin, admin, administrator, root, guest, or public."
  type        = string
  default     = "pgadmin"
}

variable "administrator_password" {
  description = "Administrator password. Leave null to generate one, which is then a sensitive output and, when key_vault_id is set, stored as a secret."
  type        = string
  default     = null
  sensitive   = true
}

variable "key_vault_id" {
  description = "Key Vault to store the generated administrator password and connection string in. Only used when administrator_password is null."
  type        = string
  default     = null
}

variable "entra_authentication_enabled" {
  description = "Enable Entra ID authentication in addition to password auth. Lets applications connect with managed identity tokens instead of a stored password."
  type        = bool
  default     = true
}

variable "password_authentication_enabled" {
  description = "Keep password authentication enabled. Set false only once every client uses Entra ID, and set an entra administrator first."
  type        = bool
  default     = true
}

variable "entra_administrator" {
  description = "Entra ID principal made server administrator, e.g. { object_id = \"<group-object-id>\", principal_name = \"platform-dba\", principal_type = \"Group\" }."
  type = object({
    object_id      = string
    principal_name = string
    principal_type = optional(string, "Group")
  })
  default = null
}

variable "delegated_subnet_id" {
  description = "Subnet for VNet-integrated (private access) deployment. The subnet must be delegated to Microsoft.DBforPostgreSQL/flexibleServers and contain nothing else. Choosing private access at creation is permanent -- you cannot switch a server to public later."
  type        = string
  default     = null
}

variable "private_dns_zone_id" {
  description = "Private DNS zone for the server, required when delegated_subnet_id is set. Use privatelink.postgres.database.azure.com."
  type        = string
  default     = null
}

variable "public_network_access_enabled" {
  description = "Allow public access. Ignored when delegated_subnet_id is set, since VNet integration is exclusive with public access."
  type        = bool
  default     = false
}

variable "firewall_rules" {
  description = "Firewall rules for public access, keyed by rule name. Use { start_ip = \"0.0.0.0\", end_ip = \"0.0.0.0\" } to allow Azure services."
  type = map(object({
    start_ip = string
    end_ip   = string
  }))
  default = {}
}

variable "backup_retention_days" {
  description = "Backup retention in days, 7 to 35."
  type        = number
  default     = 7

  validation {
    condition     = var.backup_retention_days >= 7 && var.backup_retention_days <= 35
    error_message = "backup_retention_days must be between 7 and 35."
  }
}

variable "geo_redundant_backup_enabled" {
  description = "Replicate backups to the paired region. Cannot be changed after creation."
  type        = bool
  default     = false
}

variable "maintenance_window" {
  description = "Preferred maintenance window. Leave null for a system-managed schedule."
  type = object({
    day_of_week  = number
    start_hour   = number
    start_minute = optional(number, 0)
  })
  default = null
}

variable "databases" {
  description = "Databases to create, keyed by database name."
  type = map(object({
    charset   = optional(string, "UTF8")
    collation = optional(string, "en_US.utf8")
  }))
  default = {}
}

variable "server_configurations" {
  description = "Server parameters to set, keyed by parameter name, e.g. { \"max_connections\" = \"200\", \"azure.extensions\" = \"UUID-OSSP,PGCRYPTO\" }. Some parameters require a restart, which Azure performs for you."
  type        = map(string)
  default     = {}
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream server logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
