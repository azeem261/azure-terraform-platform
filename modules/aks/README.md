# aks

AKS cluster with Entra ID integration, workload identity, and ACR attachment.

Opinionated defaults worth knowing about:
- Azure CNI Overlay: pod IPs come from pod_cidr, not your VNet, so you stop
needing enormous subnets to run a few thousand pods.
- Workload identity and the OIDC issuer are on: pods authenticate to Azure with
federated tokens rather than secrets you have to rotate.
- ACR access is granted by role assignment on the kubelet identity, which is what
`az aks update --attach-acr` does under the hood. Doing it here keeps it in
state instead of being invisible drift.

The ignore_changes on node counts matters: with auto_scaling_enabled the cluster
autoscaler owns the live count, so without it every plan after a scaling event
would show a spurious change and try to undo the autoscaler.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/aks"

  location = "..."
  name = "..."
  resource_group_name = "..."
}
```

## Resources

- `azurerm_kubernetes_cluster`
- `azurerm_kubernetes_cluster_node_pool`
- `azurerm_monitor_diagnostic_setting`
- `azurerm_role_assignment`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Azure region. |
| `name` | `string` | AKS cluster name. |
| `resource_group_name` | `string` | Resource group to create the cluster in. Node resources land in a separate auto-generated group. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `additional_node_pools` | `map(object({ vm_size = string node_co...` | `{}` | Extra node pools keyed by pool name. Linux pool names must be 1-12 lowercase alphanumeric characters. For interruptible batch work set priority = "Spot" with eviction_policy = "Delete". |
| `api_server_authorized_ip_ranges` | `list(string)` | `[]` | CIDRs allowed to reach the public API server. Empty means open to the internet, which is the first default worth fixing on any public cluster. |
| `attached_acr_ids` | `list(string)` | `[]` | Container registry IDs to grant the kubelet identity AcrPull on. This is what lets nodes pull images without imagePullSecrets. |
| `automatic_upgrade_channel` | `string` | `patch` | Control plane auto-upgrade channel: patch, stable, rapid, node-image, or none. |
| `azure_policy_enabled` | `bool` | `true` | Install the Azure Policy add-on (Gatekeeper) for admission control. |
| `azure_rbac_enabled` | `bool` | `true` | Authorise Kubernetes API access with Azure RBAC role assignments instead of in-cluster RoleBindings. |
| `cost_analysis_enabled` | `bool` | `false` | Surface per-namespace cost data in the portal. Requires sku_tier Standard or Premium. |
| `default_node_pool` | `object({ name = optional(string, "sys...` | `{}` | The system node pool. Keep it small and reserve it for system pods by setting |
| `dns_prefix` | `string` | `null` | DNS prefix for the API server FQDN. Defaults to the cluster name. |
| `dns_service_ip` | `string` | `172.16.0.10` | IP of the cluster DNS service. Must sit inside service_cidr. |
| `entra_admin_group_object_ids` | `list(string)` | `[]` | Entra ID group object IDs granted cluster-admin. Combined with azure_rbac_enabled and local_account_disabled, this removes static kubeconfig credentials from the picture entirely. |
| `identity_ids` | `list(string)` | `[]` | User-assigned identity IDs, required when identity_type is UserAssigned. |
| `identity_type` | `string` | `SystemAssigned` | Cluster identity: SystemAssigned or UserAssigned. UserAssigned is required when the cluster needs permissions before it exists, such as userDefinedRouting or a BYO private DNS zone. |
| `image_cleaner_enabled` | `bool` | `true` | Automatically remove unused images from nodes. |
| `keda_enabled` | `bool` | `false` | Enable the managed KEDA add-on for event-driven autoscaling. |
| `key_vault_secrets_provider_enabled` | `bool` | `true` | Install the Secrets Store CSI driver with the Azure Key Vault provider. |
| `kubernetes_version` | `string` | `null` | Kubernetes minor version, e.g. "1.31". Leave null to take the region default. Pin this in prod so a provider upgrade never moves your control plane. |
| `load_balancer_sku` | `string` | `standard` | Load balancer SKU: standard or basic. Basic is retired for new work. |
| `local_account_disabled` | `bool` | `false` | Disable the static local admin kubeconfig. Recommended, but populate entra_admin_group_object_ids first or you will lock yourself out of the cluster. |
| `log_analytics_workspace_id` | `string` | `null` | Workspace for Container Insights and control plane diagnostics. Leave null to disable both. |
| `maintenance_window_auto_upgrade` | `object({ frequency = optional(string,...` | `null` | Weekly window for control plane auto-upgrades. Leave null to let Azure choose any time. |
| `microsoft_defender_enabled` | `bool` | `false` | Enable Microsoft Defender for Containers. Requires log_analytics_workspace_id. |
| `network_data_plane` | `string` | `azure` | Data plane: azure or cilium. |
| `network_plugin` | `string` | `azure` | CNI: azure, kubenet, or none. Use azure. |
| `network_plugin_mode` | `string` | `overlay` | Set "overlay" for Azure CNI Overlay, which keeps pod IPs off your VNet address space and is the right default for most clusters. Set null for node-subnet mode. |
| `network_policy` | `string` | `calico` | Network policy engine: azure, calico, or cilium. Cilium requires network_data_plane = cilium. |
| `node_os_upgrade_channel` | `string` | `NodeImage` | Node OS auto-upgrade channel: None, Unmanaged, SecurityPatch, or NodeImage. |
| `oidc_issuer_enabled` | `bool` | `true` | Publish an OIDC issuer URL for the cluster. Required for workload identity. |
| `outbound_type` | `string` | `loadBalancer` | Egress method: loadBalancer, userDefinedRouting, managedNATGateway, or userAssignedNATGateway. userDefinedRouting requires a route table already sending 0.0.0.0/0 somewhere sane. |
| `pod_cidr` | `string` | `10.244.0.0/16` | CIDR for pod IPs when network_plugin_mode is overlay. Ignored otherwise. |
| `pod_subnet_id` | `string` | `null` | Separate subnet for pod IPs when using Azure CNI in node-subnet mode. Leave null with overlay mode, which allocates pod IPs from pod_cidr instead. |
| `private_cluster_enabled` | `bool` | `false` | Keep the API server on a private IP. Your CI agent then needs a network path to it: a self-hosted agent inside the VNet, or a peered network. |
| `private_dns_zone_id` | `string` | `null` | Private DNS zone for the API server when private_cluster_enabled is true. Use "System" to let AKS manage it, "None" to bring your own resolution, or a zone resource ID. |
| `run_command_enabled` | `bool` | `true` | Allow az aks command invoke. Useful for reaching a private cluster from CI, and also a bypass of your network controls, so decide deliberately. |
| `secret_rotation_interval` | `string` | `2m` | How often the Key Vault CSI driver re-reads secrets. |
| `service_cidr` | `string` | `172.16.0.0/16` | CIDR for Kubernetes service IPs. Must not overlap your VNet or any peered network. |
| `sku_tier` | `string` | `Standard` | Control plane tier: Free, Standard, or Premium. Free carries no SLA; use Standard for anything that matters. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |
| `vertical_pod_autoscaler_enabled` | `bool` | `false` | Enable the managed vertical pod autoscaler. |
| `vnet_subnet_id` | `string` | `null` | Subnet for node NICs. Required for any production cluster; leave null only for a throwaway cluster on managed networking. |
| `web_app_routing_dns_zone_ids` | `list(string)` | `[]` | DNS zone IDs the application routing add-on may manage records in. |
| `web_app_routing_enabled` | `bool` | `false` | Enable the managed NGINX ingress add-on (application routing). |
| `workload_identity_enabled` | `bool` | `true` | Enable Entra Workload ID so pods get tokens through federated service accounts instead of stored secrets. Requires oidc_issuer_enabled. |

## Outputs

| Name | Description |
|---|---|
| `fqdn` | Public API server FQDN, or null on a private cluster. |
| `id` | AKS cluster resource ID. |
| `identity_principal_id` | Principal ID of the cluster control plane identity. |
| `key_vault_secrets_provider_identity_object_id` | Object ID of the Key Vault CSI driver identity, or null when the add-on is disabled. Grant this Key Vault Secrets User to let pods mount secrets. |
| `kube_config_raw` | Admin kubeconfig. Sensitive, and empty when local_account_disabled is true. Prefer az aks get-credentials with Entra ID over consuming this. **(sensitive)** |
| `kubelet_identity_client_id` | Client ID of the kubelet identity. |
| `kubelet_identity_object_id` | Object ID of the kubelet identity. This is the principal that pulls images, so grant it AcrPull rather than the cluster identity. |
| `name` | AKS cluster name. |
| `node_pool_names` | Names of the additional node pools created by this module. |
| `node_resource_group` | Auto-generated resource group holding node VMs, disks and load balancers. |
| `oidc_issuer_url` | OIDC issuer URL. Use this as the issuer when federating a managed identity to a Kubernetes service account. |
| `private_fqdn` | Private API server FQDN, populated only for private clusters. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
