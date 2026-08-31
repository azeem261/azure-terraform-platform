# Naming + tagging convention for every module in this library.
#
# Pattern (Microsoft CAF aligned):  <abbrev>-<workload>-<env>-<region>-<instance>
#   rg-payments-dev-weu-001, vnet-payments-dev-weu-001, aks-payments-dev-weu-001
#
# Resources whose Azure name rules forbid dashes get a compacted form:
#   stpaymentsdevweu001, crpaymentsdevweu001
#
# This module creates nothing. It is pure computation, so it is safe and cheap
# to call once per stack and pass `names` / `tags` down to every other module.

# A variable validation block cannot reference another variable, so the allow-list
# check lives here instead. It fails at plan, before anything is created.
check "environment_is_recognised" {
  assert {
    condition     = length(var.allowed_environments) == 0 || contains(var.allowed_environments, var.environment)
    error_message = "environment \"${var.environment}\" is not in allowed_environments (${join(", ", var.allowed_environments)}). Add it there if the estate genuinely uses it, or fix the typo."
  }
}

locals {
  # Region long name -> 3-4 char short code. Extend as you meet new regions;
  # region_short_override exists so you are never blocked by a gap here.
  region_short_map = {
    eastus             = "eus"
    eastus2            = "eus2"
    westus             = "wus"
    westus2            = "wus2"
    westus3            = "wus3"
    centralus          = "cus"
    northcentralus     = "ncus"
    southcentralus     = "scus"
    westcentralus      = "wcus"
    canadacentral      = "cac"
    canadaeast         = "cae"
    brazilsouth        = "brs"
    northeurope        = "neu"
    westeurope         = "weu"
    uksouth            = "uks"
    ukwest             = "ukw"
    francecentral      = "frc"
    francesouth        = "frs"
    germanywestcentral = "gwc"
    norwayeast         = "nwe"
    switzerlandnorth   = "szn"
    swedencentral      = "sdc"
    italynorth         = "itn"
    polandcentral      = "plc"
    spaincentral       = "spc"
    uaenorth           = "uan"
    qatarcentral       = "qac"
    israelcentral      = "ilc"
    southafricanorth   = "san"
    eastasia           = "ea"
    southeastasia      = "sea"
    japaneast          = "jpe"
    japanwest          = "jpw"
    koreacentral       = "krc"
    australiaeast      = "aue"
    australiasoutheast = "ause"
    centralindia       = "inc"
    southindia         = "ins"
    westindia          = "inw"
  }

  location_key = lower(replace(var.location, " ", ""))
  region_short = coalesce(var.region_short_override, try(local.region_short_map[local.location_key], null), substr(local.location_key, 0, 4))

  # Ordered name segments. compact() drops instance when the caller passes "".
  segments = compact([var.workload, var.environment, local.region_short, var.instance])
  suffix   = join("-", local.segments)
  # Dash-free, lowercase form for storage accounts and container registries.
  suffix_compact = lower(join("", local.segments))

  # Resource types whose names accept dashes.
  dashed_abbrev = {
    resource_group             = "rg"
    virtual_network            = "vnet"
    subnet                     = "snet"
    network_security_group     = "nsg"
    route_table                = "rt"
    nat_gateway                = "ng"
    public_ip                  = "pip"
    public_ip_prefix           = "ippre"
    network_interface          = "nic"
    load_balancer              = "lbi"
    application_gateway        = "agw"
    firewall                   = "afw"
    bastion_host               = "bas"
    vpn_gateway                = "vpng"
    private_endpoint           = "pep"
    private_link_service       = "pls"
    user_assigned_identity     = "id"
    key_vault                  = "kv"
    log_analytics_workspace    = "log"
    application_insights       = "appi"
    data_collection_rule       = "dcr"
    action_group               = "ag"
    linux_vm                   = "vmlnx"
    windows_vm                 = "vmwin"
    vm_scale_set               = "vmss"
    availability_set           = "avail"
    disk                       = "disk"
    kubernetes_cluster         = "aks"
    service_plan               = "asp"
    web_app                    = "app"
    function_app               = "func"
    container_app_environment  = "cae"
    container_app              = "ca"
    postgresql_server          = "psql"
    mysql_server               = "mysql"
    sql_server                 = "sqlsrv"
    sql_database               = "sqldb"
    cosmosdb_account           = "cosmos"
    redis_cache                = "redis"
    eventhub_namespace         = "evhns"
    eventhub                   = "evh"
    servicebus_namespace       = "sbns"
    storage_account_dashed     = "sa"
    search_service             = "srch"
    ai_services                = "ais"
    ai_foundry                 = "hub"
    ai_foundry_project         = "proj"
    openai                     = "oai"
    machine_learning_workspace = "mlw"
    recovery_services_vault    = "rsv"
    automation_account         = "aa"
    api_management             = "apim"
    front_door                 = "afd"
    traffic_manager            = "traf"
    dns_zone                   = "dnsz"
  }

  # Resource types requiring lowercase alphanumeric only.
  compact_abbrev = {
    storage_account    = "st"
    container_registry = "cr"
  }

  dashed_names = {
    for key, abbrev in local.dashed_abbrev : key => "${abbrev}-${local.suffix}"
  }

  compact_names = {
    for key, abbrev in local.compact_abbrev : key => substr("${abbrev}${local.suffix_compact}", 0, 24)
  }

  # Key Vault is capped at 24 characters by Azure; truncate rather than fail at apply.
  length_capped_names = {
    key_vault = substr(local.dashed_names["key_vault"], 0, 24)
  }

  names = merge(local.dashed_names, local.compact_names, local.length_capped_names)

  base_tags = {
    workload           = var.workload
    environment        = var.environment
    location           = local.location_key
    criticality        = var.criticality
    dataClassification = var.data_classification
    managedBy          = "terraform"
    repository         = var.repository
  }

  optional_tags = {
    for key, value in {
      costCenter = var.cost_center
      owner      = var.owner
    } : key => value if value != null
  }

  tags = merge(local.base_tags, local.optional_tags, var.extra_tags)
}
