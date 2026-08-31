# Private endpoints: subresource and DNS zone lookup

A private endpoint needs two things right, and both fail silently when wrong:

1. **`subresource_names`** — which sub-service you are connecting to. Azure rejects an
   unknown value, but a *valid but wrong* value gives you an endpoint to the wrong
   thing.
2. **The private DNS zone** — without a zone group, the service FQDN keeps resolving
   to its public IP, so traffic leaves the VNet and everything appears to work while
   your network controls do nothing.

Zone names must match Microsoft's exactly. Do not type them: use the
`well_known_zones` output of `modules/private-dns-zone`, or `private_dns_zones` on the
foundation stack, which takes the friendly handles in the last column.

## Lookup table

| Service | `subresource_names` | Private DNS zone | Handle |
|---|---|---|---|
| Storage — blob | `["blob"]` | `privatelink.blob.core.windows.net` | `blob` |
| Storage — file | `["file"]` | `privatelink.file.core.windows.net` | `file` |
| Storage — queue | `["queue"]` | `privatelink.queue.core.windows.net` | `queue` |
| Storage — table | `["table"]` | `privatelink.table.core.windows.net` | `table` |
| Storage — Data Lake | `["dfs"]` | `privatelink.dfs.core.windows.net` | `dfs` |
| Storage — static web | `["web"]` | `privatelink.web.core.windows.net` | `web_static` |
| Key Vault | `["vault"]` | `privatelink.vaultcore.azure.net` | `key_vault` |
| Managed HSM | `["managedhsm"]` | `privatelink.managedhsm.azure.net` | `managed_hsm` |
| App Configuration | `["configurationStores"]` | `privatelink.azconfig.io` | `app_config` |
| Container Registry | `["registry"]` | `privatelink.azurecr.io` | `container_registry` |
| App Service / Functions | `["sites"]` | `privatelink.azurewebsites.net` | `app_service` |
| Container Apps | `["managedEnvironments"]` | `privatelink.azurecontainerapps.io` | `container_apps` |
| AKS API server | `["management"]` | `privatelink.<region>.azmk8s.io` | region-specific |
| PostgreSQL Flexible | *not used — VNet injection* | `privatelink.postgres.database.azure.com` | `postgresql` |
| MySQL Flexible | *not used — VNet injection* | `privatelink.mysql.database.azure.com` | `mysql` |
| Azure SQL | `["sqlServer"]` | `privatelink.database.windows.net` | `sql_server` |
| Cosmos DB — SQL API | `["Sql"]` | `privatelink.documents.azure.com` | `cosmos_sql` |
| Cosmos DB — MongoDB | `["MongoDB"]` | `privatelink.mongo.cosmos.azure.com` | `cosmos_mongo` |
| Cosmos DB — Table | `["Table"]` | `privatelink.table.cosmos.azure.com` | `cosmos_table` |
| Cosmos DB — Gremlin | `["Gremlin"]` | `privatelink.gremlin.cosmos.azure.com` | `cosmos_gremlin` |
| Redis Cache | `["redisCache"]` | `privatelink.redis.cache.windows.net` | `redis` |
| Service Bus | `["namespace"]` | `privatelink.servicebus.windows.net` | `servicebus` |
| Event Hubs (Premium only) | `["namespace"]` | `privatelink.servicebus.windows.net` | `eventhub` |
| Event Grid topic | `["topic"]` | `privatelink.eventgrid.azure.net` | `eventgrid` |
| AI Services / Foundry | `["account"]` | `privatelink.services.ai.azure.com` | `ai_services` |
| Azure OpenAI | `["account"]` | `privatelink.openai.azure.com` | `openai` |
| Cognitive Services | `["account"]` | `privatelink.cognitiveservices.azure.com` | `cognitive_services` |
| AI Foundry hub | `["amlworkspace"]` | `privatelink.api.azureml.ms` | `ai_foundry_api` |
| AI Foundry notebooks | `["amlworkspace"]` | `privatelink.notebooks.azure.net` | `ai_foundry_notebook` |
| AI Search | `["searchService"]` | `privatelink.search.windows.net` | `search` |
| Log Analytics / AMPLS | `["azuremonitor"]` | `privatelink.monitor.azure.com` | `monitor` |
| Databricks | `["databricks_ui_api"]` | `privatelink.azuredatabricks.net` | `databricks` |
| Synapse SQL | `["Sql"]` | `privatelink.sql.azuresynapse.net` | `synapse_sql` |
| Data Factory | `["dataFactory"]` | `privatelink.datafactory.azure.net` | `data_factory` |
| Purview | `["account"]` | `privatelink.purview.azure.com` | `purview` |
| IoT Hub | `["iotHub"]` | `privatelink.azure-devices.net` | `iot_hub` |

Notes:

- **Azure OpenAI and AI Services need three zones in practice** — `openai`,
  `cognitive_services` and `ai_services` — because SDKs and the portal use different
  hostnames. Create all three if you are locking the account down.
- **AI Foundry needs two zones**, `ai_foundry_api` and `ai_foundry_notebook`.
- **Event Hubs private endpoints are Premium-only.** Standard namespaces can only be
  restricted with the IP and VNet firewall.
- **PostgreSQL and MySQL Flexible Server use VNet injection**, not private endpoints.
  The server goes into a delegated subnet and you still need the privatelink zone for
  name resolution. That choice is permanent at creation.
- **AKS and Azure Monitor zones embed the region**, so build them with interpolation:
  `"privatelink.${var.location}.azmk8s.io"`.

## Usage

```hcl
# In the environment tfvars: create and link the zones you need.
private_dns_zones = ["blob", "key_vault", "postgresql", "cosmos_sql"]
```

```hcl
# Anywhere you need an endpoint, resolve the zone by handle rather than by name.
module "blob_endpoint" {
  source = "../../modules/private-endpoint"

  name                = "pep-blob-${var.foundation.names["resource_group"]}"
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  subnet_id                      = var.foundation.subnet_ids["endpoints"]
  private_connection_resource_id = var.foundation.storage_account_id
  subresource_names              = ["blob"]

  private_dns_zone_ids = [
    var.foundation.private_dns_zone_ids[
      var.foundation.well_known_private_dns_zones["blob"]
    ]
  ]
}
```

The `endpoints` subnet in the default layout already has
`private_endpoint_network_policies = "Disabled"`, which private endpoints require.

## Verifying it actually works

From a VM inside the VNet, the FQDN must resolve to a private (10.x) address:

```bash
nslookup <account>.blob.core.windows.net
# Expect a CNAME to <account>.privatelink.blob.core.windows.net
# and an A record in your endpoints subnet range.
```

A public IP here means the endpoint exists but DNS is not wired — check that the zone
is linked to the VNet and that the endpoint has a DNS zone group.
