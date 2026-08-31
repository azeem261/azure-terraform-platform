# data-platform

Data platform: PostgreSQL, Cosmos DB and Event Hubs, with optional private
endpoints.

Note the asymmetry in how private networking works across these three services,
because it trips people up:

PostgreSQL  - VNet *injection*. The server lives in a delegated subnet and needs
no private endpoint. This is chosen at creation and is permanent.
Cosmos DB   - private *endpoint*, plus its privatelink DNS zone.
Event Hubs  - private endpoint, Premium SKU only for the endpoint itself.

So postgresql_private_access_enabled and private_endpoints_enabled are separate
switches doing genuinely different things, not two names for the same idea.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "data_platform" {
  source = "./stacks/data-platform"

  foundation = {}
}
```

## Modules used

- [`cosmosdb`](../../modules/cosmosdb)
- [`eventhub`](../../modules/eventhub)
- [`postgresql-flexible`](../../modules/postgresql-flexible)
- [`private-endpoint`](../../modules/private-endpoint)
- [`redis`](../../modules/redis)
- [`service-bus`](../../modules/service-bus)

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `foundation` | `object({ resource_group_name = string...` | Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `cosmosdb_consistency_level` | `string` | `Session` | Default consistency level. Session suits most applications. |
| `cosmosdb_containers` | `map(object({ partition_key_paths = li...` | `{}` | Containers keyed by "database/container". The partition key is permanent, so choose one with high cardinality and even write distribution. |
| `cosmosdb_databases` | `map(object({ throughput = optional(nu...` | `{}` | SQL API databases keyed by name. Leave throughput null when serverless. |
| `cosmosdb_enabled` | `bool` | `false` | Deploy a Cosmos DB account. |
| `cosmosdb_serverless` | `bool` | `true` | Use serverless capacity. Good for spiky or low-volume workloads; rules out autoscale and multi-region writes. |
| `event_hubs` | `map(object({ partition_count = option...` | `{}` | Event hubs keyed by name. partition_count caps consumer parallelism and cannot be raised on Basic or Standard, so size it for peak. |
| `eventhub_capacity` | `number` | `1` | Throughput units (Basic and Standard) or processing units (Premium). |
| `eventhub_enabled` | `bool` | `false` | Deploy an Event Hubs namespace. |
| `eventhub_sku` | `string` | `Standard` | Namespace SKU: Basic, Standard, or Premium. |
| `postgresql_backup_retention_days` | `number` | `7` | Backup retention in days (7-35). |
| `postgresql_configurations` | `map(string)` | `{}` | Server parameters, e.g. { "max_connections" = "200" }. |
| `postgresql_databases` | `map(object({ charset = optional(strin...` | `{}` | Databases to create, keyed by name. |
| `postgresql_enabled` | `bool` | `false` | Deploy a PostgreSQL flexible server. |
| `postgresql_entra_administrator` | `\"Group\" }."` | `null` | Entra ID principal made server administrator, e.g. { object_id = "...", principal_name = "platform-dba", principal_type = "Group" }. |
| `postgresql_high_availability_mode` | `string` | `null` | High availability: ZoneRedundant, SameZone, or null. Unsupported on Burstable SKUs. |
| `postgresql_private_access_enabled` | `bool` | `true` | Deploy the server VNet-integrated into the data subnet. This choice is permanent -- a server cannot move between private and public access. |
| `postgresql_sku_name` | `string` | `B_Standard_B1ms` | Compute SKU. B_Standard_B1ms for dev, GP_Standard_D2ds_v5 for general purpose. Burstable (B_) SKUs cannot use high availability. |
| `postgresql_storage_mb` | `number` | `32768` | Storage in MB. Can grow but never shrink. |
| `postgresql_version` | `string` | `16` | PostgreSQL major version as a string, e.g. "16". |
| `private_endpoints_enabled` | `bool` | `false` | Create private endpoints for the data services in the endpoints subnet, with DNS registration in the matching privatelink zones. Requires those zones to exist in the foundation. |
| `redis_capacity` | `number` | `1` | Size within the family. C0 and C1 are shared-core and unsuitable for production latency. Note that scaling down is not supported. |
| `redis_enabled` | `bool` | `false` | Deploy an Azure Cache for Redis. |
| `redis_entra_auth_enabled` | `bool` | `false` | Enable Entra ID authentication so applications connect with a managed identity token instead of an access key. |
| `redis_family` | `string` | `C` | Size family: C for Basic and Standard, P for Premium. |
| `redis_maxmemory_policy` | `string` | `volatile-lru` | Eviction policy: volatile-lru, allkeys-lru, or noeviction. Use allkeys-lru for a pure cache. |
| `redis_sku_name` | `string` | `Standard` | Basic (single node, no SLA), Standard (replicated pair), or Premium (clustering, persistence, zones). |
| `service_bus_capacity` | `number` | `1` | Messaging units for Premium (1, 2, 4, 8, or 16). Ignored on Basic and Standard. |
| `service_bus_enabled` | `bool` | `false` | Deploy a Service Bus namespace. Use this over Event Hubs when you need per-message handling, ordering, dead-lettering or pub/sub topics rather than a high-throughput event stream. |
| `service_bus_queues` | `map(object({ max_size_in_megabytes = ...` | `{}` | Queues keyed by name. See the service-bus module for the full field list; the defaults dead-letter on expiry after 10 delivery attempts. |
| `service_bus_sku` | `string` | `Standard` | Namespace SKU: Basic (queues only), Standard, or Premium (private endpoints, VNet rules, predictable latency). |
| `service_bus_topics` | `map(object({ max_size_in_megabytes = ...` | `{}` | Topics with their subscriptions, keyed by topic name. A subscription sql_filter uses SQL syntax, e.g. "eventType = 'OrderPlaced'". |

## Outputs

| Name | Description |
|---|---|
| `cosmosdb_endpoint` | Cosmos DB account endpoint, or null when disabled. |
| `cosmosdb_id` | Cosmos DB account resource ID, or null. |
| `event_hub_ids` | Map of event hub name to resource ID. |
| `eventhub_namespace_fqdn` | Event Hubs namespace FQDN, or null when disabled. This is the bootstrap server for Kafka-protocol clients. |
| `postgresql_administrator_login` | PostgreSQL administrator username, or null. |
| `postgresql_database_names` | Databases created on the server. |
| `postgresql_fqdn` | PostgreSQL server FQDN, or null when disabled. Use as the connection host. |
| `postgresql_password_secret_id` | Key Vault secret ID holding the generated PostgreSQL password, or null. Retrieve it with: az keyvault secret show --id <this>. |
| `private_endpoint_ip_addresses` | Map of private endpoint key to the private IP assigned to it. |
| `redis_hostname` | Redis hostname, or null when disabled. Connect on the SSL port with TLS. |
| `redis_ssl_port` | Redis TLS port, or null when disabled. |
| `service_bus_endpoint` | Service Bus namespace endpoint, or null when disabled. Clients using Entra ID need only this. |
| `service_bus_queue_ids` | Map of Service Bus queue name to resource ID. |
| `service_bus_topic_ids` | Map of Service Bus topic name to resource ID. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
