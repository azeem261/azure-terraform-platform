# storage-account

Storage account with secure defaults, optional firewall, and data-plane children.

Defaults chosen: TLS 1.2 floor, no anonymous blob access, blob versioning and
7-day soft delete on. The firewall stays open by default because closing it also
closes Terraform's own data-plane path -- container, queue, table and share
creation all go through the data plane, so a Deny default action from a build
agent whose egress IP is not allow-listed fails the apply, not the plan.
Lock it down by setting network_rules_default_action = "Deny" together with
allowed_ip_rules / allowed_subnet_ids that include your runner.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/storage-account"

  location = "..."
  name = "..."
  resource_group_name = "..."
}
```

## Resources

- `azurerm_monitor_diagnostic_setting`
- `azurerm_storage_account`
- `azurerm_storage_container`
- `azurerm_storage_queue`
- `azurerm_storage_share`
- `azurerm_storage_table`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Azure region. |
| `name` | `string` | Storage account name. Globally unique, 3-24 chars, lowercase letters and digits only. |
| `resource_group_name` | `string` | Resource group to create the account in. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `access_tier` | `string` | `Hot` | Default blob access tier: Hot or Cool. |
| `account_kind` | `string` | `StorageV2` | Account kind. StorageV2 for general purpose; BlockBlobStorage for premium block blobs. |
| `account_replication_type` | `string` | `LRS` | Replication: LRS, ZRS, GRS, RAGRS, GZRS, or RAGZRS. ZRS or better for prod. |
| `account_tier` | `string` | `Standard` | Performance tier: Standard or Premium. |
| `allow_nested_items_to_be_public` | `bool` | `false` | Permit containers and blobs to be configured for anonymous public access. Keep false unless you are deliberately hosting public assets. |
| `allowed_ip_rules` | `list(string)` | `[]` | Public IPs or CIDR ranges allowed through the firewall. Azure rejects private RFC1918 ranges here. |
| `allowed_subnet_ids` | `list(string)` | `[]` | Subnet IDs allowed through the firewall. Each needs the Microsoft.Storage service endpoint enabled. |
| `blob_change_feed_enabled` | `bool` | `false` | Record an ordered log of all blob changes. |
| `blob_delete_retention_days` | `number` | `7` | Days deleted blobs remain recoverable (1-365). Set 0 to disable soft delete. |
| `blob_versioning_enabled` | `bool` | `true` | Keep previous versions of blobs. Recommended for anything holding state. |
| `container_delete_retention_days` | `number` | `7` | Days deleted containers remain recoverable (1-365). Set 0 to disable. |
| `containers` | `map(object({ access_type = optional(s...` | `{}` | Blob containers to create, keyed by container name. access_type should stay private in nearly all cases. |
| `file_shares` | `map(object({ quota_gb = optional(numb...` | `{}` | File shares to create, keyed by share name, with quota in GB. |
| `identity_ids` | `list(string)` | `[]` | User-assigned identity IDs, required when identity_type includes UserAssigned. |
| `identity_type` | `string` | `SystemAssigned` | Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None. |
| `is_hns_enabled` | `bool` | `false` | Enable hierarchical namespace (Data Lake Storage Gen2). Cannot be changed after creation. |
| `log_analytics_workspace_id` | `string` | `null` | Workspace to stream blob diagnostics to. Leave null to skip diagnostic settings. |
| `min_tls_version` | `string` | `TLS1_2` | Minimum TLS version accepted. Leave at TLS1_2 unless a legacy client forces otherwise. |
| `network_rules_bypass` | `list(string)` | `["AzureServices"]` | Traffic categories allowed to bypass the firewall: any of AzureServices, Logging, Metrics, None. |
| `network_rules_default_action` | `string` | `Allow` | Firewall action for unmatched traffic: Allow or Deny. Deny plus explicit rules is the hardened posture. |
| `public_network_access_enabled` | `bool` | `true` | Allow access from public endpoints. When set false, Terraform itself loses the data-plane path, so create containers in a separate apply or from inside the network. |
| `queues` | `list(string)` | `[]` | Storage queues to create, by name. |
| `shared_access_key_enabled` | `bool` | `true` | Allow authentication with the account access keys. Prefer false and use Entra ID / managed identity, but note that some services (and `azurerm_storage_container` data-plane calls) still need keys. |
| `tables` | `list(string)` | `[]` | Storage tables to create, by name. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |

## Outputs

| Name | Description |
|---|---|
| `container_names` | Names of the blob containers created by this module. |
| `id` | Storage account resource ID. |
| `identity_principal_id` | Principal ID of the account's system-assigned identity, or null when it has none. |
| `name` | Storage account name. |
| `primary_access_key` | Primary account access key. Sensitive; empty when shared_access_key_enabled is false. **(sensitive)** |
| `primary_blob_endpoint` | Primary blob service endpoint URL. |
| `primary_connection_string` | Primary connection string. Sensitive. Prefer managed identity over passing this around. **(sensitive)** |
| `primary_dfs_endpoint` | Primary Data Lake (DFS) endpoint URL, relevant when is_hns_enabled is true. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
