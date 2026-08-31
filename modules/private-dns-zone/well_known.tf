# Azure privatelink DNS zone names, keyed by a friendly service handle.
#
# These are published by Microsoft and must be reproduced exactly. Reference them
# through the well_known_zones output instead of typing zone names in your stacks:
#
#   module "dns" {
#     source              = "../../modules/private-dns-zone"
#     resource_group_name = module.rg.name
#     zones = [
#       module.dns_names.well_known_zones["blob"],
#       module.dns_names.well_known_zones["key_vault"],
#     ]
#   }
#
# Region-specific zones (some AKS and Azure Monitor zones embed the region) are not
# listed here -- build those with the region interpolated, e.g.
#   "privatelink.${var.location}.azmk8s.io"

locals {
  well_known_zones = {
    # Storage
    blob       = "privatelink.blob.core.windows.net"
    file       = "privatelink.file.core.windows.net"
    queue      = "privatelink.queue.core.windows.net"
    table      = "privatelink.table.core.windows.net"
    dfs        = "privatelink.dfs.core.windows.net"
    web_static = "privatelink.web.core.windows.net"

    # Security and identity
    key_vault   = "privatelink.vaultcore.azure.net"
    managed_hsm = "privatelink.managedhsm.azure.net"
    app_config  = "privatelink.azconfig.io"
    attestation = "privatelink.attest.azure.net"

    # Containers and apps
    container_registry = "privatelink.azurecr.io"
    app_service        = "privatelink.azurewebsites.net"
    container_apps     = "privatelink.azurecontainerapps.io"
    signalr            = "privatelink.service.signalr.net"

    # Databases
    postgresql       = "privatelink.postgres.database.azure.com"
    mysql            = "privatelink.mysql.database.azure.com"
    mariadb          = "privatelink.mariadb.database.azure.com"
    sql_server       = "privatelink.database.windows.net"
    cosmos_sql       = "privatelink.documents.azure.com"
    cosmos_mongo     = "privatelink.mongo.cosmos.azure.com"
    cosmos_table     = "privatelink.table.cosmos.azure.com"
    cosmos_gremlin   = "privatelink.gremlin.cosmos.azure.com"
    redis            = "privatelink.redis.cache.windows.net"
    redis_enterprise = "privatelink.redisenterprise.cache.azure.net"

    # Messaging
    servicebus = "privatelink.servicebus.windows.net"
    eventhub   = "privatelink.servicebus.windows.net"
    eventgrid  = "privatelink.eventgrid.azure.net"
    relay      = "privatelink.servicebus.windows.net"

    # AI, ML and search
    ai_services         = "privatelink.services.ai.azure.com"
    openai              = "privatelink.openai.azure.com"
    cognitive_services  = "privatelink.cognitiveservices.azure.com"
    ai_foundry_api      = "privatelink.api.azureml.ms"
    ai_foundry_notebook = "privatelink.notebooks.azure.net"
    search              = "privatelink.search.windows.net"

    # Management and data platform
    automation     = "privatelink.azure-automation.net"
    backup         = "privatelink.backup.windowsazure.com"
    monitor        = "privatelink.monitor.azure.com"
    oms_opinsights = "privatelink.oms.opinsights.azure.com"
    ods_opinsights = "privatelink.ods.opinsights.azure.com"
    agentsvc       = "privatelink.agentsvc.azure-automation.net"
    databricks     = "privatelink.azuredatabricks.net"
    synapse_sql    = "privatelink.sql.azuresynapse.net"
    synapse_dev    = "privatelink.dev.azuresynapse.net"
    purview        = "privatelink.purview.azure.com"
    data_factory   = "privatelink.datafactory.azure.net"
    grafana        = "privatelink.grafana.azure.com"
    batch          = "privatelink.batch.azure.com"
    iot_hub        = "privatelink.azure-devices.net"
  }
}
