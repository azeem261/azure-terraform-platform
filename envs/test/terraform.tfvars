# Test environment.
#
# Shaped like prod but sized down, so integration tests exercise the real topology.

subscription_id = "00000000-0000-0000-0000-000000000000" # REPLACE

# Set this to your actual repo name; it becomes a tag on every resource.
repository = "azureTerraform"

workload    = "payments"
environment = "test"
location    = "westeurope"

owner       = "platform-team"
cost_center = "CC-1234"
criticality = "medium"

address_space = ["10.20.0.0/16"]

log_retention_days = 30

key_vault_purge_protection_enabled   = false
key_vault_soft_delete_retention_days = 30

storage_replication_type = "ZRS"

bastion_enabled                    = true
resource_group_delete_lock_enabled = false

# Private endpoints exercised here so prod is not the first place they are tried.
private_dns_zones = ["blob", "key_vault", "postgresql", "cosmos_sql"]

aks_enabled = false
aks = {
  sku_tier = "Standard"
  default_node_pool = {
    vm_size                      = "Standard_D2s_v5"
    min_count                    = 2
    max_count                    = 4
    only_critical_addons_enabled = true
  }
  additional_node_pools = {
    apps = {
      vm_size   = "Standard_D4s_v5"
      min_count = 1
      max_count = 4
    }
  }
}

ai_enabled = false
ai = {
  search_sku = "standard"
}

apps_enabled = false
apps = {
  app_service_enabled              = true
  app_service_sku                  = "P0v3"
  app_service_staging_slot_enabled = true
  app_service_runtime = {
    node_version = "20-lts"
  }
  app_service_health_check_path = "/healthz"
}

data_enabled = false
data = {
  postgresql_enabled               = true
  postgresql_sku_name              = "GP_Standard_D2ds_v5"
  postgresql_backup_retention_days = 14
  postgresql_databases = {
    appdb = {}
  }
  private_endpoints_enabled = true
}

vms_enabled = false
