variable "foundation" {
  description = <<-DESC
    Output of the platform-foundation stack. Build it in your env root as:

      foundation = {
        resource_group_name        = module.foundation.resource_group_name
        location                   = module.foundation.location
        tags                       = module.foundation.tags
        names                      = module.foundation.naming.names
        subnet_ids                 = module.foundation.subnet_ids
        log_analytics_workspace_id = module.foundation.log_analytics_workspace_id
        key_vault_id               = module.foundation.key_vault_id
      }
  DESC
  type = object({
    resource_group_name        = string
    location                   = string
    tags                       = map(string)
    names                      = map(string)
    subnet_ids                 = map(string)
    log_analytics_workspace_id = optional(string)
    key_vault_id               = optional(string)
    private_dns_zone_ids       = optional(map(string), {})
  })
}

variable "node_subnet_key" {
  description = "Key in foundation.subnet_ids to place AKS nodes in."
  type        = string
  default     = "aks"
}

variable "registry_enabled" {
  description = "Create a container registry and attach it to the cluster."
  type        = bool
  default     = true
}

variable "registry_sku" {
  description = "Registry SKU: Basic, Standard, or Premium. Premium is needed for private endpoints and geo-replication."
  type        = string
  default     = "Standard"
}

variable "existing_registry_ids" {
  description = "Registry IDs to attach in addition to (or instead of) the one this stack creates. The kubelet identity is granted AcrPull on each."
  type        = list(string)
  default     = []
}

variable "kubernetes_version" {
  description = "Kubernetes minor version, e.g. \"1.31\". Leave null for the region default. Pin it for prod."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "Control plane tier: Free, Standard, or Premium."
  type        = string
  default     = "Standard"
}

variable "default_node_pool" {
  description = "System node pool settings. See the aks module for the full field list."
  type = object({
    name       = optional(string, "system")
    vm_size    = optional(string, "Standard_D2s_v5")
    node_count = optional(number, 2)

    auto_scaling_enabled = optional(bool, true)
    min_count            = optional(number, 2)
    max_count            = optional(number, 4)

    zones                        = optional(list(string), ["1", "2", "3"])
    os_disk_size_gb              = optional(number, 128)
    os_disk_type                 = optional(string, "Managed")
    os_sku                       = optional(string, "AzureLinux")
    max_pods                     = optional(number, 60)
    only_critical_addons_enabled = optional(bool, false)
    node_labels                  = optional(map(string), {})
    temporary_name_for_rotation  = optional(string, "systemtmp")
  })
  default = {}
}

variable "additional_node_pools" {
  description = "Workload node pools keyed by pool name. See the aks module for the full field list."
  type = map(object({
    vm_size    = string
    node_count = optional(number, 1)

    auto_scaling_enabled = optional(bool, true)
    min_count            = optional(number, 1)
    max_count            = optional(number, 5)

    zones           = optional(list(string), ["1", "2", "3"])
    os_type         = optional(string, "Linux")
    os_sku          = optional(string, "AzureLinux")
    os_disk_size_gb = optional(number, 128)
    os_disk_type    = optional(string, "Managed")
    max_pods        = optional(number, 60)
    mode            = optional(string, "User")

    priority        = optional(string, "Regular")
    eviction_policy = optional(string)
    spot_max_price  = optional(number)

    node_labels                 = optional(map(string), {})
    node_taints                 = optional(list(string), [])
    temporary_name_for_rotation = optional(string)
  }))
  default = {}
}

variable "private_cluster_enabled" {
  description = "Keep the API server private. Your CI agent then needs a network path into the VNet."
  type        = bool
  default     = false
}

variable "api_server_authorized_ip_ranges" {
  description = "CIDRs allowed to reach a public API server. Set this on any public cluster."
  type        = list(string)
  default     = []
}

variable "entra_admin_group_object_ids" {
  description = "Entra ID groups granted cluster-admin."
  type        = list(string)
  default     = []
}

variable "local_account_disabled" {
  description = "Disable the static admin kubeconfig. Set entra_admin_group_object_ids first."
  type        = bool
  default     = false
}

variable "network_plugin_mode" {
  description = "Set \"overlay\" for Azure CNI Overlay, or null for node-subnet mode."
  type        = string
  default     = "overlay"
}

variable "service_cidr" {
  description = "CIDR for Kubernetes service IPs. Must not overlap the VNet."
  type        = string
  default     = "172.16.0.0/16"
}

variable "dns_service_ip" {
  description = "Cluster DNS service IP, inside service_cidr."
  type        = string
  default     = "172.16.0.10"
}

variable "pod_cidr" {
  description = "CIDR for pod IPs in overlay mode."
  type        = string
  default     = "10.244.0.0/16"
}

variable "keda_enabled" {
  description = "Enable the managed KEDA add-on."
  type        = bool
  default     = false
}

variable "web_app_routing_enabled" {
  description = "Enable the managed NGINX ingress add-on."
  type        = bool
  default     = false
}

variable "microsoft_defender_enabled" {
  description = "Enable Microsoft Defender for Containers."
  type        = bool
  default     = false
}

variable "workload_identities" {
  description = <<-DESC
    Managed identities federated to Kubernetes service accounts, keyed by a logical
    name. This is the secretless path for pods that need Azure access.

    Each entry names the namespace and service account to federate, plus the roles the
    identity should hold:

      workload_identities = {
        api = {
          namespace       = "payments"
          service_account = "api"
          role_assignments = {
            kv = { scope = module.foundation.key_vault_id, role_definition_name = "Key Vault Secrets User" }
          }
        }
      }

    After apply, annotate the service account with the client_id from the
    workload_identity_client_ids output.
  DESC
  type = map(object({
    namespace       = string
    service_account = string
    role_assignments = optional(map(object({
      scope                = string
      role_definition_name = string
    })), {})
  }))
  default = {}
}
