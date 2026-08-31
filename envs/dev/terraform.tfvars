# Dev environment.
#
# Cheap, permissive, and fully destroyable. Nothing here should be load-bearing.
# Apply with:  ./scripts/tf.ps1 -Env dev -Action apply

subscription_id = "00000000-0000-0000-0000-000000000000" # REPLACE

# Set this to your actual repo name; it becomes a tag on every resource.
repository = "azureTerraform"

workload    = "payments"
environment = "dev"
location    = "westeurope"

owner       = "platform-team"
cost_center = "CC-1234"
criticality = "low"

# Give each environment a non-overlapping range. The subnet layout is derived from
# this automatically, so nothing else needs changing when you pick a different block.
address_space = ["10.10.0.0/16"]

log_retention_days = 30
log_daily_quota_gb = 5 # hard cap on dev log spend

key_vault_purge_protection_enabled   = false # dev vaults should be destroyable
key_vault_soft_delete_retention_days = 7

storage_replication_type = "LRS"

bastion_enabled                    = false
resource_group_delete_lock_enabled = false

# ---------------------------------------------------------------------------
# Add-ons. Flip a flag to true and re-plan.
# ---------------------------------------------------------------------------

aks_enabled = false
aks = {
  sku_tier = "Free" # no SLA, but free for a dev cluster
  default_node_pool = {
    vm_size   = "Standard_D2s_v5"
    min_count = 1
    max_count = 3
    zones     = ["1"] # single zone keeps dev cheap
  }
}

ai_enabled = false
ai = {
  search_sku          = "basic"
  search_semantic_sku = "free"
  model_deployments = {
    "gpt-4o-mini" = {
      model_name = "gpt-4o-mini"
      capacity   = 10
    }
    "text-embedding-3-large" = {
      model_name = "text-embedding-3-large"
      capacity   = 10
    }
  }
}

apps_enabled = false
apps = {
  app_service_enabled = true
  app_service_sku     = "B1"
  app_service_runtime = {
    node_version = "20-lts"
  }
  app_service_health_check_path = "/healthz"
}

data_enabled = false
data = {
  postgresql_enabled  = true
  postgresql_sku_name = "B_Standard_B1ms"
  postgresql_databases = {
    appdb = {}
  }
  cosmosdb_enabled    = false
  cosmosdb_serverless = true
}

vms_enabled = false
vms = {
  linux_vms = {
    "vm-dev-jump" = {
      size = "Standard_B2s"
      # No key supplied, so Terraform generates one into the platform Key Vault.
    }
  }
}
