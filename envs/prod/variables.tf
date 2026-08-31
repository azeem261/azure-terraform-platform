# Environment-root variables.
#
# This file is intentionally the same across dev, test and prod -- only the .tfvars
# values differ. If you need to change the shape of an environment, edit main.tf here
# rather than adding more toggles.

variable "subscription_id" {
  description = "Target Azure subscription ID. Set per environment so a dev apply can never reach prod."
  type        = string
}

variable "workload" {
  description = "Short workload name, 2-12 lowercase alphanumeric chars."
  type        = string
}

variable "environment" {
  description = "Environment short code: dev, test, stg, prod, or sbx."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "instance" {
  description = "Instance number for names."
  type        = string
  default     = "001"
}

variable "owner" {
  description = "Team accountable for the environment. Emitted as a tag."
  type        = string
  default     = null
}

variable "cost_center" {
  description = "Chargeback code. Emitted as a tag."
  type        = string
  default     = null
}

variable "criticality" {
  description = "Business criticality tag."
  type        = string
  default     = "medium"
}

variable "extra_tags" {
  description = "Additional tags merged over the generated defaults."
  type        = map(string)
  default     = {}
}

variable "repository" {
  description = "Name of the git repository managing this environment, emitted as a tag. Set this if you rename the repo."
  type        = string
  default     = "azureTerraform"
}

# ---------------------------------------------------------------------------
# Foundation
# ---------------------------------------------------------------------------

variable "address_space" {
  description = "VNet address space. Give each environment its own non-overlapping range."
  type        = list(string)
}

variable "subnets" {
  description = "Subnet layout. Leave null to use the foundation stack defaults, which assume a 10.10.0.0/16 space -- override this whenever address_space differs."
  type        = any
  default     = null
}

variable "log_retention_days" {
  description = "Log Analytics retention in days."
  type        = number
  default     = 30
}

variable "log_daily_quota_gb" {
  description = "Daily Log Analytics ingestion cap in GB. -1 means unlimited."
  type        = number
  default     = -1
}

variable "key_vault_purge_protection_enabled" {
  description = "Enable Key Vault purge protection. True for prod."
  type        = bool
  default     = false
}

variable "key_vault_soft_delete_retention_days" {
  description = "Key Vault soft-delete window in days."
  type        = number
  default     = 7
}

variable "key_vault_admin_principal_ids" {
  description = "Principals granted Key Vault Administrator, e.g. the platform team group object ID."
  type        = list(string)
  default     = []
}

variable "storage_replication_type" {
  description = "Storage replication. LRS for dev, ZRS or GZRS for prod."
  type        = string
  default     = "LRS"
}

variable "storage_containers" {
  description = "Blob containers to create in the workload storage account."
  type = map(object({
    access_type = optional(string, "private")
    metadata    = optional(map(string), {})
  }))
  default = {}
}

variable "bastion_enabled" {
  description = "Deploy Azure Bastion, so VMs need no public IPs."
  type        = bool
  default     = false
}

variable "private_dns_zones" {
  description = "Friendly privatelink zone handles to create and link, e.g. [\"blob\", \"key_vault\", \"postgresql\"]."
  type        = list(string)
  default     = []
}

variable "grafana_enabled" {
  description = "Deploy Azure Managed Grafana for dashboards over the estate's metrics."
  type        = bool
  default     = false
}

variable "grafana_sku" {
  description = "Managed Grafana SKU: Standard, or Essential for a cheaper sandbox with no SLA."
  type        = string
  default     = "Standard"
}

variable "grafana_admin_principal_ids" {
  description = "Principals granted Grafana Admin. Azure Contributor does not grant dashboard access; this does."
  type        = list(string)
  default     = []
}

variable "grafana_viewer_principal_ids" {
  description = "Principals granted Grafana Viewer, the right role for most of the team."
  type        = list(string)
  default     = []
}

variable "grafana_monitor_reader_scopes" {
  description = "Extra scopes the Grafana identity can read metrics from, beyond this environment's own resource group."
  type        = list(string)
  default     = []
}

variable "route_tables" {
  description = "Route tables to create and attach, keyed by logical name. subnet_keys names the subnets that get the table. See stacks/platform-foundation for the egress-control pattern."
  type = map(object({
    subnet_keys                   = optional(list(string), [])
    bgp_route_propagation_enabled = optional(bool, true)

    routes = optional(map(object({
      address_prefix      = string
      next_hop_type       = string
      next_hop_ip_address = optional(string)
    })), {})
  }))
  default = {}
}

variable "nat_gateways" {
  description = "NAT gateways to create and attach, keyed by logical name. Use one for a stable egress IP a partner can allow-list."
  type = map(object({
    subnet_keys = optional(list(string), [])

    zones                   = optional(list(string), [])
    idle_timeout_in_minutes = optional(number, 4)
    public_ip_count         = optional(number, 1)
    public_ip_prefix_length = optional(number)
  }))
  default = {}
}

variable "resource_group_delete_lock_enabled" {
  description = "Place a CanNotDelete lock on the resource group. True for prod."
  type        = bool
  default     = false
}

# ---------------------------------------------------------------------------
# Add-on stacks. Each block is inert until its *_enabled flag is true.
# ---------------------------------------------------------------------------
