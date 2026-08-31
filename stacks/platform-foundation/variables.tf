variable "workload" {
  description = "Short workload name, 2-12 lowercase alphanumeric chars, e.g. \"payments\"."
  type        = string
}

variable "environment" {
  description = "Environment short code: dev, test, stg, prod, or sbx."
  type        = string
}

variable "location" {
  description = "Azure region, e.g. \"westeurope\"."
  type        = string
}

variable "instance" {
  description = "Instance number for names, e.g. \"001\". Set \"\" to omit."
  type        = string
  default     = "001"
}

variable "owner" {
  description = "Team or individual accountable for these resources. Emitted as a tag."
  type        = string
  default     = null
}

variable "cost_center" {
  description = "Chargeback code. Emitted as a tag."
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

variable "extra_tags" {
  description = "Additional tags merged over the generated defaults."
  type        = map(string)
  default     = {}
}

variable "address_space" {
  description = "VNet address space, e.g. [\"10.10.0.0/16\"]. Plan this against your wider estate before first apply -- changing it later means rebuilding the network."
  type        = list(string)
  default     = ["10.10.0.0/16"]
}

variable "subnets" {
  description = <<-DESC
    Subnet layout. Leave empty to use the derived default layout, which is carved out
    of address_space with cidrsubnet so it works for any /16 or larger block:

      workloads  <base>/22  general VMs and scale sets
      aks        <base>/22  AKS nodes (overlay mode, so pod IPs are not from here)
      apps       <base>/24  App Service VNet integration (delegated to serverFarms)
      data       <base>/24  delegated to PostgreSQL flexible server
      endpoints  <base>/24  private endpoints, network policies disabled
      appgw      <base>/24  Application Gateway (Azure requires a dedicated subnet)
      bastion    <base>/26  AzureBastionSubnet, /26 is the Azure minimum

    For 10.10.0.0/16 that yields 10.10.0.0/22, 10.10.4.0/22, 10.10.8.0/24,
    10.10.9.0/24, 10.10.10.0/24, 10.10.11.0/24 and 10.10.12.0/26.

    Supply your own map to take full control. The keys are logical handles the add-on
    stacks look up, so keep these names if you want those stacks to line up.
  DESC
  type = map(object({
    name             = optional(string)
    address_prefixes = list(string)

    service_endpoints                 = optional(list(string), [])
    private_endpoint_network_policies = optional(string, "Enabled")
    default_outbound_access_enabled   = optional(bool, false)

    create_network_security_group = optional(bool, true)
    security_rules = optional(list(object({
      name                         = string
      priority                     = number
      direction                    = string
      access                       = string
      protocol                     = string
      description                  = optional(string)
      source_port_range            = optional(string)
      source_port_ranges           = optional(list(string))
      destination_port_range       = optional(string)
      destination_port_ranges      = optional(list(string))
      source_address_prefix        = optional(string)
      source_address_prefixes      = optional(list(string))
      destination_address_prefix   = optional(string)
      destination_address_prefixes = optional(list(string))
    })), [])

    delegation = optional(object({
      service_name = string
      actions      = optional(list(string))
    }))

    route_table_id = optional(string)
    nat_gateway_id = optional(string)
  }))
  default = {}
}

variable "log_retention_days" {
  description = "Log Analytics retention in days. 30 keeps dev cheap; raise it for prod audit requirements."
  type        = number
  default     = 30
}

variable "log_daily_quota_gb" {
  description = "Daily Log Analytics ingestion cap in GB, as a spend guard. -1 means unlimited."
  type        = number
  default     = -1
}

variable "application_insights_enabled" {
  description = "Create a workspace-based Application Insights component."
  type        = bool
  default     = true
}

variable "key_vault_purge_protection_enabled" {
  description = "Enable Key Vault purge protection. Turn this on for prod. It is irreversible and it makes destroy leave the vault name reserved."
  type        = bool
  default     = false
}

variable "key_vault_soft_delete_retention_days" {
  description = "Key Vault soft-delete window in days (7-90)."
  type        = number
  default     = 7
}

variable "key_vault_allowed_ip_rules" {
  description = "Public IPs allowed through the Key Vault firewall, e.g. your build agent egress. Leave empty to leave the firewall open."
  type        = list(string)
  default     = []
}

variable "key_vault_admin_principal_ids" {
  description = "Principals granted Key Vault Administrator, e.g. your platform team group object ID."
  type        = list(string)
  default     = []
}

variable "grant_current_principal_key_vault_admin" {
  description = "Grant the identity running Terraform Key Vault Administrator, so the same apply can write secrets."
  type        = bool
  default     = true
}

variable "storage_enabled" {
  description = "Create a general-purpose storage account for the workload."
  type        = bool
  default     = true
}

variable "storage_replication_type" {
  description = "Storage replication: LRS for dev, ZRS or GZRS for prod."
  type        = string
  default     = "LRS"
}

variable "storage_containers" {
  description = "Blob containers to create in the workload storage account, keyed by name."
  type = map(object({
    access_type = optional(string, "private")
    metadata    = optional(map(string), {})
  }))
  default = {}
}

variable "bastion_enabled" {
  description = "Deploy Azure Bastion into the bastion subnet, so VMs need no public IPs."
  type        = bool
  default     = false
}

variable "bastion_sku" {
  description = "Bastion SKU: Developer, Basic, Standard, or Premium."
  type        = string
  default     = "Standard"
}

variable "private_dns_zones" {
  description = "Private DNS zone handles to create and link to the VNet, using the friendly keys from the private-dns-zone module (blob, key_vault, container_registry, postgresql, openai, ai_services, search, and so on). Only needed when you use private endpoints."
  type        = list(string)
  default     = []
}

variable "resource_group_delete_lock_enabled" {
  description = "Place a CanNotDelete lock on the resource group. Recommended for prod; it blocks terraform destroy until removed."
  type        = bool
  default     = false
}

variable "subnet_plan" {
  description = <<-DESC
    Sizing plan used to derive the default subnet layout from address_space, when
    `subnets` is left empty. newbits and netnum are the cidrsubnet arguments:
    for a /16 base, newbits 6 gives a /22, 8 gives a /24, and 10 gives a /26.

    Adjust this to resize the standard layout without writing out full CIDRs. To depart
    from the layout entirely, set `subnets` instead and this is ignored.
  DESC
  type = map(object({
    newbits = number
    netnum  = number

    name                              = optional(string)
    service_endpoints                 = optional(list(string), [])
    private_endpoint_network_policies = optional(string, "Enabled")
    create_network_security_group     = optional(bool, true)

    delegation = optional(object({
      service_name = string
      actions      = optional(list(string))
    }))
  }))
  default = {
    workloads = {
      newbits = 6
      netnum  = 0
    }
    aks = {
      newbits           = 6
      netnum            = 1
      service_endpoints = ["Microsoft.Storage", "Microsoft.KeyVault", "Microsoft.ContainerRegistry"]
    }
    apps = {
      newbits = 8
      netnum  = 8
      delegation = {
        service_name = "Microsoft.Web/serverFarms"
      }
    }
    data = {
      newbits = 8
      netnum  = 9
      delegation = {
        service_name = "Microsoft.DBforPostgreSQL/flexibleServers"
      }
    }
    endpoints = {
      newbits = 8
      netnum  = 10
      # Private endpoints require the subnet policy to be relaxed.
      private_endpoint_network_policies = "Disabled"
    }
    appgw = {
      newbits = 8
      netnum  = 11
    }
    bastion = {
      # Azure requires this exact name and a /26 or larger.
      name                          = "AzureBastionSubnet"
      newbits                       = 10
      netnum                        = 48
      create_network_security_group = false
    }
  }
}

variable "repository" {
  description = "Name of the git repository managing this environment, emitted as a tag."
  type        = string
  default     = "azureTerraform"
}

variable "route_tables" {
  description = <<-DESC
    Route tables to create and attach, keyed by a logical name. subnet_keys lists which
    subnets (by their key in `subnets`) get this table.

    The usual egress-control pattern:

      route_tables = {
        egress = {
          bgp_route_propagation_enabled = false
          subnet_keys                   = ["workloads", "aks"]
          routes = {
            default = {
              address_prefix      = "0.0.0.0/0"
              next_hop_type       = "VirtualAppliance"
              next_hop_ip_address = "10.0.1.4"
            }
          }
        }
      }

    If a subnet holding AKS gets a 0.0.0.0/0 route, the cluster also needs
    outbound_type = "userDefinedRouting" and the firewall must already allow the AKS
    required egress FQDNs, or nodes never reach Ready.
  DESC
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
  description = <<-DESC
    NAT gateways to create and attach, keyed by a logical name. subnet_keys lists which
    subnets get this gateway.

    Use one for a stable egress IP a partner can allow-list. Each public IP provides
    64,512 SNAT ports; set public_ip_prefix_length instead of public_ip_count when the
    partner wants a single CIDR.

    A NAT gateway is zonal, not zone-redundant: to survive a zone failure, create one
    per zone and attach each to that zone's subnets. A subnet cannot use both a NAT
    gateway and a load balancer outbound rule.
  DESC
  type = map(object({
    subnet_keys = optional(list(string), [])

    zones                   = optional(list(string), [])
    idle_timeout_in_minutes = optional(number, 4)
    public_ip_count         = optional(number, 1)
    public_ip_prefix_length = optional(number)
  }))
  default = {}
}

variable "grafana_enabled" {
  description = "Deploy Azure Managed Grafana, wired to read the estate's metrics. The workspace identity is granted Monitoring Reader on the resource group automatically."
  type        = bool
  default     = false
}

variable "grafana_sku" {
  description = "Managed Grafana SKU: Standard, or Essential for a cheaper sandbox with no SLA."
  type        = string
  default     = "Standard"
}

variable "grafana_major_version" {
  description = "Grafana major version, e.g. \"11\"."
  type        = string
  default     = "11"
}

variable "grafana_zone_redundancy_enabled" {
  description = "Spread Grafana across availability zones. Standard SKU only, and fixed at creation."
  type        = bool
  default     = false
}

variable "grafana_admin_principal_ids" {
  description = "Principals granted Grafana Admin. Note that Azure Contributor does NOT grant dashboard access; this does."
  type        = list(string)
  default     = []
}

variable "grafana_viewer_principal_ids" {
  description = "Principals granted Grafana Viewer, which is the right role for most of the team."
  type        = list(string)
  default     = []
}

variable "grafana_monitor_reader_scopes" {
  description = "Extra scopes to grant the Grafana identity Monitoring Reader on, beyond this stack's own resource group. Use a subscription ID to chart the whole estate."
  type        = list(string)
  default     = []
}
