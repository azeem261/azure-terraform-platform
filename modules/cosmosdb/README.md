# cosmosdb

Cosmos DB (SQL API) account with databases and containers.

Permanent-at-creation decisions: free_tier_enabled, the partition key on every
container, and moving from Periodic to Continuous backup (one-way). Serverless is
also an account-level mode, not a per-container setting, and it excludes provisioned
throughput everywhere -- which is why throughput inputs are forced to null below
rather than failing at apply.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/cosmosdb"

  location = "..."
  name = "..."
  resource_group_name = "..."
}
```

## Resources

- `azurerm_cosmosdb_account`
- `azurerm_cosmosdb_sql_container`
- `azurerm_cosmosdb_sql_database`
- `azurerm_monitor_diagnostic_setting`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Primary Azure region for the account. |
| `name` | `string` | Cosmos DB account name. Globally unique, lowercase, 3-44 chars. |
| `resource_group_name` | `string` | Resource group to create the account in. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `allowed_ip_ranges` | `list(string)` | `[]` | Public IPs or CIDRs allowed through the firewall. Note Cosmos requires specific Azure portal IPs in this list if you want to browse data in the portal. |
| `allowed_subnet_ids` | `list(string)` | `[]` | Subnet IDs allowed to reach the account. Each needs the Microsoft.AzureCosmosDB service endpoint. |
| `automatic_failover_enabled` | `bool` | `true` | Let Azure fail the account over automatically when a region is unavailable. |
| `backup` | `object({ type = optional(string, "Per...` | `{}` | Backup policy. Continuous backup enables point-in-time restore; Periodic is cheaper. Switching Periodic to Continuous is one-way. |
| `consistency_level` | `string` | `Session` | Default consistency: Session, BoundedStaleness, Strong, ConsistentPrefix, or Eventual. Session is the right default for most applications; Strong forbids multi-region writes. |
| `free_tier_enabled` | `bool` | `false` | Apply the free tier discount. One account per subscription, and it cannot be changed after creation. |
| `geo_locations` | `map(object({ failover_priority = numb...` | `{}` | Additional read (or write) regions beyond the primary, keyed by region name. failover_priority must be unique and the primary always holds 0. |
| `identity_ids` | `list(string)` | `[]` | User-assigned identity IDs, required when identity_type includes UserAssigned. |
| `identity_type` | `string` | `SystemAssigned` | Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None. |
| `local_authentication_disabled` | `bool` | `false` | Disable account keys so only Entra ID RBAC works. Note that data-plane RBAC for Cosmos does not cover every SDK operation, so verify your client supports it before enabling. |
| `log_analytics_workspace_id` | `string` | `null` | Workspace to stream account logs to. Leave null to skip diagnostic settings. |
| `max_interval_in_seconds` | `number` | `300` | Maximum lag in seconds for BoundedStaleness, 5 to 86400. |
| `max_staleness_prefix` | `number` | `100000` | Maximum lag in operations for BoundedStaleness, 10 to 2147483647. |
| `multiple_write_locations_enabled` | `bool` | `false` | Enable multi-region writes. Incompatible with Strong consistency, and it makes conflict resolution your problem. |
| `public_network_access_enabled` | `bool` | `true` | Allow access from public endpoints. |
| `serverless_enabled` | `bool` | `false` | Use serverless capacity instead of provisioned throughput. Good for spiky or low-volume workloads; it caps at 5000 RU/s per container and rules out autoscale and multi-region writes. |
| `sql_containers` | `map(object({ partition_key_paths = li...` | `{}` | SQL API containers, keyed by "database/container". partition_key_paths is required and permanent, so choose a key with high cardinality and even write distribution. |
| `sql_databases` | `map(object({ throughput = optional(nu...` | `{}` | SQL API databases to create, keyed by database name. Set throughput or autoscale_max_throughput for shared database-level throughput, or leave both null and set throughput per container. Both must be null when serverless_enabled is true. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |
| `zone_redundant` | `bool` | `false` | Make the primary region zone redundant. |

## Outputs

| Name | Description |
|---|---|
| `container_names` | Keys (database/container) of the containers created by this module. |
| `database_names` | Names of the SQL databases created by this module. |
| `endpoint` | Account endpoint URL. Configure your SDK client with this. |
| `id` | Cosmos DB account resource ID. |
| `identity_principal_id` | Principal ID of the account system-assigned identity, or null. |
| `name` | Account name. |
| `primary_key` | Primary account key. Sensitive, and unusable when local_authentication_disabled is true. **(sensitive)** |
| `primary_readonly_key` | Primary read-only account key. Sensitive. **(sensitive)** |
| `read_endpoints` | Read endpoints across all configured regions. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
