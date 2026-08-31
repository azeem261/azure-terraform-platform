# postgresql-flexible

PostgreSQL Flexible Server with databases, parameters and optional Entra ID auth.

Decisions that are permanent at creation time, so get them right first:
- Private access (delegated_subnet_id) versus public access. You cannot convert a
server between the two afterwards; you migrate.
- geo_redundant_backup_enabled.
- Storage can grow but never shrink.

High availability is unavailable on Burstable (B_) SKUs, which is the usual cause of
"HA is not supported for this SKU" on a first prod apply.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/postgresql-flexible"

  location = "..."
  name = "..."
  resource_group_name = "..."
}
```

## Resources

- `azurerm_key_vault_secret`
- `azurerm_monitor_diagnostic_setting`
- `azurerm_postgresql_flexible_server`
- `azurerm_postgresql_flexible_server_active_directory_administrator`
- `azurerm_postgresql_flexible_server_configuration`
- `azurerm_postgresql_flexible_server_database`
- `azurerm_postgresql_flexible_server_firewall_rule`
- `random_password`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Azure region. |
| `name` | `string` | PostgreSQL flexible server name. Globally unique, lowercase. |
| `resource_group_name` | `string` | Resource group to create the server in. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `administrator_login` | `string` | `pgadmin` | Administrator username. Cannot be azure_superuser, azure_pg_admin, admin, administrator, root, guest, or public. |
| `administrator_password` | `string` | `null` | Administrator password. Leave null to generate one, which is then a sensitive output and, when key_vault_id is set, stored as a secret. **(sensitive)** |
| `auto_grow_enabled` | `bool` | `true` | Let Azure grow storage automatically before it fills. Worth enabling: a full disk takes the server read-only. |
| `backup_retention_days` | `number` | `7` | Backup retention in days, 7 to 35. |
| `databases` | `map(object({ charset = optional(strin...` | `{}` | Databases to create, keyed by database name. |
| `delegated_subnet_id` | `string` | `null` | Subnet for VNet-integrated (private access) deployment. The subnet must be delegated to Microsoft.DBforPostgreSQL/flexibleServers and contain nothing else. Choosing private access at creation is permanent -- you cannot switch a server to public later. |
| `entra_administrator` | `\"Group\" }."` | `null` | Entra ID principal made server administrator, e.g. { object_id = "<group-object-id>", principal_name = "platform-dba", principal_type = "Group" }. |
| `entra_authentication_enabled` | `bool` | `true` | Enable Entra ID authentication in addition to password auth. Lets applications connect with managed identity tokens instead of a stored password. |
| `firewall_rules` | `map(object({ start_ip = string end_ip...` | `{}` | Firewall rules for public access, keyed by rule name. Use { start_ip = "0.0.0.0", end_ip = "0.0.0.0" } to allow Azure services. |
| `geo_redundant_backup_enabled` | `bool` | `false` | Replicate backups to the paired region. Cannot be changed after creation. |
| `high_availability_mode` | `string` | `null` | High availability: ZoneRedundant, SameZone, or null for none. Not supported on Burstable SKUs, and roughly doubles compute cost. |
| `key_vault_id` | `string` | `null` | Key Vault to store the generated administrator password and connection string in. Only used when administrator_password is null. |
| `log_analytics_workspace_id` | `string` | `null` | Workspace to stream server logs to. Leave null to skip diagnostic settings. |
| `maintenance_window` | `object({ day_of_week = number start_h...` | `null` | Preferred maintenance window. Leave null for a system-managed schedule. |
| `password_authentication_enabled` | `bool` | `true` | Keep password authentication enabled. Set false only once every client uses Entra ID, and set an entra administrator first. |
| `postgresql_version` | `string` | `16` | Major version as a string, e.g. "16". Major version upgrades are one-way. |
| `private_dns_zone_id` | `string` | `null` | Private DNS zone for the server, required when delegated_subnet_id is set. Use privatelink.postgres.database.azure.com. |
| `public_network_access_enabled` | `bool` | `false` | Allow public access. Ignored when delegated_subnet_id is set, since VNet integration is exclusive with public access. |
| `server_configurations` | `map(string)` | `{}` | Server parameters to set, keyed by parameter name, e.g. { "max_connections" = "200", "azure.extensions" = "UUID-OSSP,PGCRYPTO" }. Some parameters require a restart, which Azure performs for you. |
| `sku_name` | `string` | `B_Standard_B1ms` | Compute SKU, e.g. B_Standard_B1ms for dev, GP_Standard_D2ds_v5 for general purpose, MO_Standard_E2ds_v5 for memory optimised. Burstable (B_) tiers do not support high availability or read replicas. |
| `standby_availability_zone` | `string` | `null` | Zone for the standby replica when high_availability_mode is ZoneRedundant. |
| `storage_mb` | `number` | `32768` | Storage in MB. Valid values step through 32768, 65536, 131072, 262144 and up. Storage can grow but never shrink. |
| `storage_tier` | `string` | `null` | IOPS tier, e.g. P4, P6, P10. Leave null to take the default for the storage size. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |
| `zone` | `string` | `null` | Availability zone for the primary, e.g. "1". Leave null to let Azure choose. |

## Outputs

| Name | Description |
|---|---|
| `administrator_login` | Administrator username, or null when password authentication is disabled. |
| `administrator_password` | Administrator password. Sensitive; retrieve with terraform output -raw administrator_password. **(sensitive)** |
| `administrator_password_secret_id` | Key Vault secret ID holding the generated password, or null when not stored in a vault. |
| `connection_string_template` | libpq connection string with the password left as a placeholder, so it is safe to log. Substitute the password from Key Vault or use an Entra ID token. |
| `database_names` | Names of the databases created by this module. |
| `fqdn` | Fully qualified domain name of the server. Use this as the connection host. |
| `id` | Server resource ID. |
| `name` | Server name. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
