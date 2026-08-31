variable "name" {
  description = "AKS cluster name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the cluster in. Node resources land in a separate auto-generated group."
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

variable "dns_prefix" {
  description = "DNS prefix for the API server FQDN. Defaults to the cluster name."
  type        = string
  default     = null
}

variable "kubernetes_version" {
  description = "Kubernetes minor version, e.g. \"1.31\". Leave null to take the region default. Pin this in prod so a provider upgrade never moves your control plane."
  type        = string
  default     = null
}

variable "sku_tier" {
  description = "Control plane tier: Free, Standard, or Premium. Free carries no SLA; use Standard for anything that matters."
  type        = string
  default     = "Standard"

  validation {
    condition     = contains(["Free", "Standard", "Premium"], var.sku_tier)
    error_message = "sku_tier must be Free, Standard, or Premium."
  }
}

variable "automatic_upgrade_channel" {
  description = "Control plane auto-upgrade channel: patch, stable, rapid, node-image, or none."
  type        = string
  default     = "patch"
}

variable "node_os_upgrade_channel" {
  description = "Node OS auto-upgrade channel: None, Unmanaged, SecurityPatch, or NodeImage."
  type        = string
  default     = "NodeImage"
}

variable "default_node_pool" {
  description = <<-DESC
    The system node pool. Keep it small and reserve it for system pods by setting
    only_critical_addons_enabled = true, then run workloads on additional_node_pools.

    temporary_name_for_rotation must be set for changes that require replacing the
    pool in place (VM size, OS disk, subnet). Without it those changes fail the apply
    with a demand that you supply one, so it is defaulted here.
  DESC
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
  description = "Extra node pools keyed by pool name. Linux pool names must be 1-12 lowercase alphanumeric characters. For interruptible batch work set priority = \"Spot\" with eviction_policy = \"Delete\"."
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

variable "vnet_subnet_id" {
  description = "Subnet for node NICs. Required for any production cluster; leave null only for a throwaway cluster on managed networking."
  type        = string
  default     = null
}

variable "pod_subnet_id" {
  description = "Separate subnet for pod IPs when using Azure CNI in node-subnet mode. Leave null with overlay mode, which allocates pod IPs from pod_cidr instead."
  type        = string
  default     = null
}

variable "network_plugin" {
  description = "CNI: azure, kubenet, or none. Use azure."
  type        = string
  default     = "azure"
}

variable "network_plugin_mode" {
  description = "Set \"overlay\" for Azure CNI Overlay, which keeps pod IPs off your VNet address space and is the right default for most clusters. Set null for node-subnet mode."
  type        = string
  default     = "overlay"
}

variable "network_policy" {
  description = "Network policy engine: azure, calico, or cilium. Cilium requires network_data_plane = cilium."
  type        = string
  default     = "calico"
}

variable "network_data_plane" {
  description = "Data plane: azure or cilium."
  type        = string
  default     = "azure"
}

variable "service_cidr" {
  description = "CIDR for Kubernetes service IPs. Must not overlap your VNet or any peered network."
  type        = string
  default     = "172.16.0.0/16"
}

variable "dns_service_ip" {
  description = "IP of the cluster DNS service. Must sit inside service_cidr."
  type        = string
  default     = "172.16.0.10"
}

variable "pod_cidr" {
  description = "CIDR for pod IPs when network_plugin_mode is overlay. Ignored otherwise."
  type        = string
  default     = "10.244.0.0/16"
}

variable "outbound_type" {
  description = "Egress method: loadBalancer, userDefinedRouting, managedNATGateway, or userAssignedNATGateway. userDefinedRouting requires a route table already sending 0.0.0.0/0 somewhere sane."
  type        = string
  default     = "loadBalancer"
}

variable "load_balancer_sku" {
  description = "Load balancer SKU: standard or basic. Basic is retired for new work."
  type        = string
  default     = "standard"
}

variable "private_cluster_enabled" {
  description = "Keep the API server on a private IP. Your CI agent then needs a network path to it: a self-hosted agent inside the VNet, or a peered network."
  type        = bool
  default     = false
}

variable "private_dns_zone_id" {
  description = "Private DNS zone for the API server when private_cluster_enabled is true. Use \"System\" to let AKS manage it, \"None\" to bring your own resolution, or a zone resource ID."
  type        = string
  default     = null
}

variable "api_server_authorized_ip_ranges" {
  description = "CIDRs allowed to reach the public API server. Empty means open to the internet, which is the first default worth fixing on any public cluster."
  type        = list(string)
  default     = []
}

variable "identity_type" {
  description = "Cluster identity: SystemAssigned or UserAssigned. UserAssigned is required when the cluster needs permissions before it exists, such as userDefinedRouting or a BYO private DNS zone."
  type        = string
  default     = "SystemAssigned"
}

variable "identity_ids" {
  description = "User-assigned identity IDs, required when identity_type is UserAssigned."
  type        = list(string)
  default     = []
}

variable "entra_admin_group_object_ids" {
  description = "Entra ID group object IDs granted cluster-admin. Combined with azure_rbac_enabled and local_account_disabled, this removes static kubeconfig credentials from the picture entirely."
  type        = list(string)
  default     = []
}

variable "azure_rbac_enabled" {
  description = "Authorise Kubernetes API access with Azure RBAC role assignments instead of in-cluster RoleBindings."
  type        = bool
  default     = true
}

variable "local_account_disabled" {
  description = "Disable the static local admin kubeconfig. Recommended, but populate entra_admin_group_object_ids first or you will lock yourself out of the cluster."
  type        = bool
  default     = false
}

variable "workload_identity_enabled" {
  description = "Enable Entra Workload ID so pods get tokens through federated service accounts instead of stored secrets. Requires oidc_issuer_enabled."
  type        = bool
  default     = true
}

variable "oidc_issuer_enabled" {
  description = "Publish an OIDC issuer URL for the cluster. Required for workload identity."
  type        = bool
  default     = true
}

variable "azure_policy_enabled" {
  description = "Install the Azure Policy add-on (Gatekeeper) for admission control."
  type        = bool
  default     = true
}

variable "key_vault_secrets_provider_enabled" {
  description = "Install the Secrets Store CSI driver with the Azure Key Vault provider."
  type        = bool
  default     = true
}

variable "secret_rotation_interval" {
  description = "How often the Key Vault CSI driver re-reads secrets."
  type        = string
  default     = "2m"
}

variable "log_analytics_workspace_id" {
  description = "Workspace for Container Insights and control plane diagnostics. Leave null to disable both."
  type        = string
  default     = null
}

variable "microsoft_defender_enabled" {
  description = "Enable Microsoft Defender for Containers. Requires log_analytics_workspace_id."
  type        = bool
  default     = false
}

variable "keda_enabled" {
  description = "Enable the managed KEDA add-on for event-driven autoscaling."
  type        = bool
  default     = false
}

variable "vertical_pod_autoscaler_enabled" {
  description = "Enable the managed vertical pod autoscaler."
  type        = bool
  default     = false
}

variable "web_app_routing_enabled" {
  description = "Enable the managed NGINX ingress add-on (application routing)."
  type        = bool
  default     = false
}

variable "web_app_routing_dns_zone_ids" {
  description = "DNS zone IDs the application routing add-on may manage records in."
  type        = list(string)
  default     = []
}

variable "attached_acr_ids" {
  description = "Container registry IDs to grant the kubelet identity AcrPull on. This is what lets nodes pull images without imagePullSecrets."
  type        = list(string)
  default     = []
}

variable "maintenance_window_auto_upgrade" {
  description = "Weekly window for control plane auto-upgrades. Leave null to let Azure choose any time."
  type = object({
    frequency   = optional(string, "Weekly")
    interval    = optional(number, 1)
    day_of_week = optional(string, "Sunday")
    start_time  = optional(string, "02:00")
    duration    = optional(number, 4)
    utc_offset  = optional(string, "+00:00")
  })
  default = null
}

variable "run_command_enabled" {
  description = "Allow az aks command invoke. Useful for reaching a private cluster from CI, and also a bypass of your network controls, so decide deliberately."
  type        = bool
  default     = true
}

variable "cost_analysis_enabled" {
  description = "Surface per-namespace cost data in the portal. Requires sku_tier Standard or Premium."
  type        = bool
  default     = false
}

variable "image_cleaner_enabled" {
  description = "Automatically remove unused images from nodes."
  type        = bool
  default     = true
}
