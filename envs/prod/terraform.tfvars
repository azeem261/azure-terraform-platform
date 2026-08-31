# Production environment.
#
# Protective settings are on: purge protection, a resource group delete lock, zonal
# redundancy, longer retention. Expect terraform destroy to refuse to run here, which
# is the point.

subscription_id = "00000000-0000-0000-0000-000000000000" # REPLACE

# Set this to your actual repo name; it becomes a tag on every resource.
repository = "azureTerraform"

workload    = "payments"
environment = "prod"
location    = "westeurope"

owner       = "platform-team"
cost_center = "CC-1234"
criticality = "high"

extra_tags = {
  changeControl = "required"
}

address_space = ["10.30.0.0/16"]

log_retention_days = 90
log_daily_quota_gb = -1 # never drop prod telemetry to save money

key_vault_purge_protection_enabled   = true
key_vault_soft_delete_retention_days = 90

storage_replication_type = "GZRS"

bastion_enabled                    = true
resource_group_delete_lock_enabled = true

private_dns_zones = ["blob", "key_vault", "container_registry", "postgresql", "cosmos_sql", "openai", "search"]

aks_enabled = false
aks = {
  sku_tier               = "Standard"
  local_account_disabled = true
  # Populate with your platform admin group object ID before enabling.
  entra_admin_group_object_ids = []
  microsoft_defender_enabled   = true
  keda_enabled                 = true

  default_node_pool = {
    vm_size                      = "Standard_D4s_v5"
    min_count                    = 3
    max_count                    = 6
    zones                        = ["1", "2", "3"]
    only_critical_addons_enabled = true
  }

  additional_node_pools = {
    apps = {
      vm_size   = "Standard_D8s_v5"
      min_count = 3
      max_count = 12
      zones     = ["1", "2", "3"]
    }
  }
}

ai_enabled = false
ai = {
  ai_services_local_auth_enabled = false # Entra ID only
  search_sku                     = "standard"
  search_replica_count           = 3 # required for the indexing SLA
  search_partition_count         = 1
}

apps_enabled = false
apps = {
  app_service_enabled              = true
  app_service_sku                  = "P1v3"
  app_service_staging_slot_enabled = true
  app_service_runtime = {
    node_version = "20-lts"
  }
  app_service_health_check_path = "/healthz"

  application_gateway_enabled  = true
  application_gateway_waf_mode = "Prevention"
}

data_enabled = false
data = {
  postgresql_enabled                = true
  postgresql_sku_name               = "GP_Standard_D4ds_v5"
  postgresql_storage_mb             = 131072
  postgresql_high_availability_mode = "ZoneRedundant"
  postgresql_backup_retention_days  = 35
  postgresql_databases = {
    appdb = {}
  }
  private_endpoints_enabled = true
}

vms_enabled = false
