# platform-foundation

Platform foundation: the shared base every workload stack attaches to.

Creates naming and tagging, the resource group, Log Analytics (plus optional App
Insights), Key Vault, the virtual network and its subnets, and optionally a storage
account, Bastion, and private DNS zones.

Everything downstream consumes this stack's outputs, so the add-on stacks
(aks-platform, ai-platform, app-platform, vm-workload) never re-derive names,
tags or subnet IDs.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "platform_foundation" {
  source = "./stacks/platform-foundation"

  environment = "..."
  location = "..."
  workload = "..."
}
```

## Modules used

- [`bastion`](../../modules/bastion)
- [`key-vault`](../../modules/key-vault)
- [`log-analytics`](../../modules/log-analytics)
- [`managed-grafana`](../../modules/managed-grafana)
- [`naming`](../../modules/naming)
- [`nat-gateway`](../../modules/nat-gateway)
- [`private-dns-zone`](../../modules/private-dns-zone)
- [`resource-group`](../../modules/resource-group)
- [`route-table`](../../modules/route-table)
- [`storage-account`](../../modules/storage-account)
- [`virtual-network`](../../modules/virtual-network)

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `environment` | `string` | Environment short code: dev, test, stg, prod, or sbx. |
| `location` | `string` | Azure region, e.g. "westeurope". |
| `workload` | `string` | Short workload name, 2-12 lowercase alphanumeric chars, e.g. "payments". |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `address_space` | `list(string)` | `["10.10.0.0/16"]` | VNet address space, e.g. ["10.10.0.0/16"]. Plan this against your wider estate before first apply -- changing it later means rebuilding the network. |
| `application_insights_enabled` | `bool` | `true` | Create a workspace-based Application Insights component. |
| `bastion_enabled` | `bool` | `false` | Deploy Azure Bastion into the bastion subnet, so VMs need no public IPs. |
| `bastion_sku` | `string` | `Standard` | Bastion SKU: Developer, Basic, Standard, or Premium. |
| `cost_center` | `string` | `null` | Chargeback code. Emitted as a tag. |
| `criticality` | `string` | `medium` | Business criticality tag: low, medium, high, or mission-critical. |
| `data_classification` | `string` | `internal` | Data classification tag: public, internal, confidential, or restricted. |
| `extra_tags` | `map(string)` | `{}` | Additional tags merged over the generated defaults. |
| `grafana_admin_principal_ids` | `list(string)` | `[]` | Principals granted Grafana Admin. Note that Azure Contributor does NOT grant dashboard access; this does. |
| `grafana_enabled` | `bool` | `false` | Deploy Azure Managed Grafana, wired to read the estate's metrics. The workspace identity is granted Monitoring Reader on the resource group automatically. |
| `grafana_major_version` | `string` | `11` | Grafana major version, e.g. "11". |
| `grafana_monitor_reader_scopes` | `list(string)` | `[]` | Extra scopes to grant the Grafana identity Monitoring Reader on, beyond this stack's own resource group. Use a subscription ID to chart the whole estate. |
| `grafana_sku` | `string` | `Standard` | Managed Grafana SKU: Standard, or Essential for a cheaper sandbox with no SLA. |
| `grafana_viewer_principal_ids` | `list(string)` | `[]` | Principals granted Grafana Viewer, which is the right role for most of the team. |
| `grafana_zone_redundancy_enabled` | `bool` | `false` | Spread Grafana across availability zones. Standard SKU only, and fixed at creation. |
| `grant_current_principal_key_vault_admin` | `bool` | `true` | Grant the identity running Terraform Key Vault Administrator, so the same apply can write secrets. |
| `instance` | `string` | `001` | Instance number for names, e.g. "001". Set "" to omit. |
| `key_vault_admin_principal_ids` | `list(string)` | `[]` | Principals granted Key Vault Administrator, e.g. your platform team group object ID. |
| `key_vault_allowed_ip_rules` | `list(string)` | `[]` | Public IPs allowed through the Key Vault firewall, e.g. your build agent egress. Leave empty to leave the firewall open. |
| `key_vault_purge_protection_enabled` | `bool` | `false` | Enable Key Vault purge protection. Turn this on for prod. It is irreversible and it makes destroy leave the vault name reserved. |
| `key_vault_soft_delete_retention_days` | `number` | `7` | Key Vault soft-delete window in days (7-90). |
| `log_daily_quota_gb` | `number` | `-1` | Daily Log Analytics ingestion cap in GB, as a spend guard. -1 means unlimited. |
| `log_retention_days` | `number` | `30` | Log Analytics retention in days. 30 keeps dev cheap; raise it for prod audit requirements. |
| `nat_gateways` | `map(object({ subnet_keys = optional(l...` | `{}` | NAT gateways to create and attach, keyed by a logical name. subnet_keys lists which |
| `owner` | `string` | `null` | Team or individual accountable for these resources. Emitted as a tag. |
| `private_dns_zones` | `list(string)` | `[]` | Private DNS zone handles to create and link to the VNet, using the friendly keys from the private-dns-zone module (blob, key_vault, container_registry, postgresql, openai, ai_services, search, and so on). Only needed when you use private endpoints. |
| `repository` | `string` | `azureTerraform` | Name of the git repository managing this environment, emitted as a tag. |
| `resource_group_delete_lock_enabled` | `bool` | `false` | Place a CanNotDelete lock on the resource group. Recommended for prod; it blocks terraform destroy until removed. |
| `route_tables` | `VirtualAppliance` | `{ address_prefix = "0.0.0.0...` | Route tables to create and attach, keyed by a logical name. subnet_keys lists which |
| `storage_containers` | `map(object({ access_type = optional(s...` | `{}` | Blob containers to create in the workload storage account, keyed by name. |
| `storage_enabled` | `bool` | `true` | Create a general-purpose storage account for the workload. |
| `storage_replication_type` | `string` | `LRS` | Storage replication: LRS for dev, ZRS or GZRS for prod. |
| `subnet_plan` | `map(object({ newbits = number netnum ...` | `{ workloads = { newbits = 6...` | Sizing plan used to derive the default subnet layout from address_space, when |
| `subnets` | `map(object({ name = optional(string) ...` | `{}` | Subnet layout. Leave empty to use the derived default layout, which is carved out |

## Outputs

| Name | Description |
|---|---|
| `application_insights_connection_string` | App Insights connection string, or null when disabled. Sensitive. **(sensitive)** |
| `application_insights_id` | App Insights component ID, or null when disabled. |
| `bastion_dns_name` | Bastion host FQDN, or null when Bastion is disabled. |
| `grafana_endpoint` | Managed Grafana URL, or null when disabled. Note that Azure Contributor does not grant access to the dashboards; a Grafana role does. |
| `grafana_identity_principal_id` | Principal ID of the Grafana workspace identity, or null. Grant this Monitoring Reader on anything else you want to chart. |
| `key_vault_id` | Key Vault resource ID. |
| `key_vault_uri` | Key Vault data-plane URI. |
| `location` | Normalised region name. |
| `log_analytics_workspace_id` | Log Analytics workspace ID. Pass to every module that accepts one. |
| `naming` | Object with names, tags, suffix and location from the naming module. Add-on stacks take this whole object so names stay consistent. |
| `nat_gateway_egress_ips` | Map of logical NAT gateway name to its egress public IP addresses. These are what a downstream partner or firewall allow-lists. |
| `nat_gateway_egress_prefixes` | Map of logical NAT gateway name to its egress CIDR, where a prefix was allocated instead of individual IPs. |
| `private_dns_zone_ids` | Map of created privatelink zone name to zone ID. Feed the relevant entry into a private endpoint. |
| `resource_group_id` | Resource group ID, useful as an RBAC scope. |
| `resource_group_name` | Resource group holding the foundation. |
| `route_table_ids` | Map of logical route table name to resource ID. |
| `storage_account_id` | Workload storage account ID, or null when storage_enabled is false. |
| `storage_account_name` | Workload storage account name, or null when disabled. |
| `subnet_ids` | Map of subnet logical key to subnet ID, e.g. subnet_ids["aks"]. |
| `tags` | Standard tag map for the workload. |
| `virtual_network_id` | VNet resource ID. |
| `virtual_network_name` | VNet name. |
| `well_known_private_dns_zones` | Lookup of friendly service handle to official privatelink zone name, so callers never hand-type them. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
