# aks-platform

AKS platform: registry, cluster, and secretless workload identities.

The workload identity wiring is the part worth understanding. For a pod to reach
Azure without a stored secret, three things must line up:
1. The cluster publishes an OIDC issuer (the aks module enables this by default).
2. A managed identity has a federated credential naming the exact issuer plus
subject "system:serviceaccount:<namespace>:<serviceaccount>".
3. The Kubernetes service account carries the azure.workload.identity/client-id
annotation with that identity's client ID.

This stack does 1 and 2. Step 3 is a Kubernetes-side change -- take the client IDs
from the workload_identity_client_ids output and put them in your manifests or Helm
values. The subject string is matched exactly, so a namespace typo fails with an
opaque token-exchange error rather than anything helpful.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "aks_platform" {
  source = "./stacks/aks-platform"

  foundation = {}
}
```

## Modules used

- [`aks`](../../modules/aks)
- [`container-registry`](../../modules/container-registry)
- [`role-assignment`](../../modules/role-assignment)
- [`user-assigned-identity`](../../modules/user-assigned-identity)

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `foundation` | `object({ resource_group_name = string...` | Output of the platform-foundation stack. Build it in your env root as: |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `additional_node_pools` | `map(object({ vm_size = string node_co...` | `{}` | Workload node pools keyed by pool name. See the aks module for the full field list. |
| `api_server_authorized_ip_ranges` | `list(string)` | `[]` | CIDRs allowed to reach a public API server. Set this on any public cluster. |
| `default_node_pool` | `object({ name = optional(string, "sys...` | `{}` | System node pool settings. See the aks module for the full field list. |
| `dns_service_ip` | `string` | `172.16.0.10` | Cluster DNS service IP, inside service_cidr. |
| `entra_admin_group_object_ids` | `list(string)` | `[]` | Entra ID groups granted cluster-admin. |
| `existing_registry_ids` | `list(string)` | `[]` | Registry IDs to attach in addition to (or instead of) the one this stack creates. The kubelet identity is granted AcrPull on each. |
| `keda_enabled` | `bool` | `false` | Enable the managed KEDA add-on. |
| `kubernetes_version` | `string` | `null` | Kubernetes minor version, e.g. "1.31". Leave null for the region default. Pin it for prod. |
| `local_account_disabled` | `bool` | `false` | Disable the static admin kubeconfig. Set entra_admin_group_object_ids first. |
| `microsoft_defender_enabled` | `bool` | `false` | Enable Microsoft Defender for Containers. |
| `network_plugin_mode` | `string` | `overlay` | Set "overlay" for Azure CNI Overlay, or null for node-subnet mode. |
| `node_subnet_key` | `string` | `aks` | Key in foundation.subnet_ids to place AKS nodes in. |
| `pod_cidr` | `string` | `10.244.0.0/16` | CIDR for pod IPs in overlay mode. |
| `private_cluster_enabled` | `bool` | `false` | Keep the API server private. Your CI agent then needs a network path into the VNet. |
| `registry_enabled` | `bool` | `true` | Create a container registry and attach it to the cluster. |
| `registry_sku` | `string` | `Standard` | Registry SKU: Basic, Standard, or Premium. Premium is needed for private endpoints and geo-replication. |
| `service_cidr` | `string` | `172.16.0.0/16` | CIDR for Kubernetes service IPs. Must not overlap the VNet. |
| `sku_tier` | `string` | `Standard` | Control plane tier: Free, Standard, or Premium. |
| `web_app_routing_enabled` | `bool` | `false` | Enable the managed NGINX ingress add-on. |
| `workload_identities` | `map(object({ namespace = string servi...` | `{}` | Managed identities federated to Kubernetes service accounts, keyed by a logical |

## Outputs

| Name | Description |
|---|---|
| `cluster_fqdn` | API server FQDN. Private clusters return null here; see cluster_private_fqdn. |
| `cluster_id` | AKS cluster resource ID. |
| `cluster_name` | AKS cluster name. Use with: az aks get-credentials -g <rg> -n <name>. |
| `cluster_private_fqdn` | Private API server FQDN, populated only for private clusters. |
| `kubeconfig_command` | Ready-to-run command to fetch cluster credentials. |
| `kubelet_identity_object_id` | Kubelet identity object ID. This is the principal that pulls images. |
| `node_resource_group` | Auto-generated resource group holding node VMs, disks and load balancers. |
| `oidc_issuer_url` | Cluster OIDC issuer URL, used as the issuer for federated credentials. |
| `registry_id` | Registry resource ID, or null when none was created. |
| `registry_login_server` | Registry login server, or null when no registry was created. Use as the image prefix. |
| `workload_identity_client_ids` | Map of workload identity key to client ID. Put these in the azure.workload.identity/client-id annotation on the matching Kubernetes service account. |
| `workload_identity_principal_ids` | Map of workload identity key to principal (object) ID, for any further role assignments. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
