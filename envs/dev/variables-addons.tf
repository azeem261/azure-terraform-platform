# Add-on stack settings.
#
# Each add-on has an *_enabled flag and one settings object. Every field inside the
# object is optional with a default, so a .tfvars file only states what it changes:
#
#   aks_enabled = true
#   aks = {
#     sku_tier          = "Standard"
#     default_node_pool = { vm_size = "Standard_D4s_v5", min_count = 3, max_count = 8 }
#   }
#
# These mirror the corresponding stack variables. For a knob not exposed here, wire it
# through in main.tf rather than growing another indirection layer.

variable "aks_enabled" {
  description = "Deploy the AKS platform stack (registry, cluster, workload identities)."
  type        = bool
  default     = false
}

variable "aks" {
  description = "Settings for the aks-platform stack. All fields optional."
  type = object({
    kubernetes_version         = optional(string)
    sku_tier                   = optional(string, "Standard")
    registry_enabled           = optional(bool, true)
    registry_sku               = optional(string, "Standard")
    private_cluster_enabled    = optional(bool, false)
    local_account_disabled     = optional(bool, false)
    keda_enabled               = optional(bool, false)
    web_app_routing_enabled    = optional(bool, false)
    microsoft_defender_enabled = optional(bool, false)

    api_server_authorized_ip_ranges = optional(list(string), [])
    entra_admin_group_object_ids    = optional(list(string), [])

    service_cidr   = optional(string, "172.16.0.0/16")
    dns_service_ip = optional(string, "172.16.0.10")
    pod_cidr       = optional(string, "10.244.0.0/16")

    default_node_pool = optional(object({
      name       = optional(string, "system")
      vm_size    = optional(string, "Standard_D2s_v5")
      node_count = optional(number, 2)

      auto_scaling_enabled = optional(bool, true)
      min_count            = optional(number, 2)
      max_count            = optional(number, 4)

      zones                        = optional(list(string), ["1", "2", "3"])
      os_disk_size_gb              = optional(number, 128)
      os_disk_type                 = optional(string, "Managed")
      os_sku                       = optional(string, "AzureLinux")
      max_pods                     = optional(number, 60)
      only_critical_addons_enabled = optional(bool, false)
      node_labels                  = optional(map(string), {})
      temporary_name_for_rotation  = optional(string, "systemtmp")
    }), {})

    additional_node_pools = optional(map(object({
      vm_size    = string
      node_count = optional(number, 1)

      auto_scaling_enabled = optional(bool, true)
      min_count            = optional(number, 1)
      max_count            = optional(number, 5)

      zones           = optional(list(string), ["1", "2", "3"])
      os_type         = optional(string, "Linux")
      os_sku          = optional(string, "AzureLinux")
      os_disk_size_gb = optional(number, 128)
      os_disk_type    = optional(string, "Managed")
      max_pods        = optional(number, 60)
      mode            = optional(string, "User")

      priority        = optional(string, "Regular")
      eviction_policy = optional(string)
      spot_max_price  = optional(number)

      node_labels                 = optional(map(string), {})
      node_taints                 = optional(list(string), [])
      temporary_name_for_rotation = optional(string)
    })), {})

    workload_identities = optional(map(object({
      namespace       = string
      service_account = string
      role_assignments = optional(map(object({
        scope                = string
        role_definition_name = string
      })), {})
    })), {})
  })
  default = {}
}

variable "ai_enabled" {
  description = "Deploy the AI platform stack (AI Services with model deployments, AI Search, optional Foundry hub)."
  type        = bool
  default     = false
}

variable "ai" {
  description = "Settings for the ai-platform stack. All fields optional. Leave model_deployments null to take the stack's default chat plus embedding pair."
  type = object({
    ai_services_enabled            = optional(bool, true)
    ai_services_kind               = optional(string, "AIServices")
    ai_services_local_auth_enabled = optional(bool, true)
    ai_services_allowed_ip_rules   = optional(list(string), [])

    model_deployments = optional(map(object({
      model_name    = string
      model_version = optional(string)
      model_format  = optional(string, "OpenAI")

      sku_name = optional(string, "GlobalStandard")
      capacity = optional(number, 10)

      version_upgrade_option     = optional(string, "OnceNewDefaultVersionAvailable")
      rai_policy_name            = optional(string)
      dynamic_throttling_enabled = optional(bool, false)
    })), null)

    search_enabled         = optional(bool, true)
    search_sku             = optional(string, "standard")
    search_semantic_sku    = optional(string, "free")
    search_replica_count   = optional(number, 1)
    search_partition_count = optional(number, 1)

    foundry_hub_enabled                    = optional(bool, false)
    foundry_managed_network_isolation_mode = optional(string, "Disabled")
    foundry_container_registry_id          = optional(string)

    foundry_projects = optional(map(object({
      friendly_name = optional(string)
      description   = optional(string)

      identity_type = optional(string, "SystemAssigned")
      identity_ids  = optional(list(string), [])

      high_business_impact_enabled = optional(bool, false)
    })), {})

    ai_developer_principal_ids = optional(list(string), [])
    application_principal_ids  = optional(list(string), [])
  })
  default = {}
}

variable "apps_enabled" {
  description = "Deploy the app platform stack (App Service, Container Apps, Application Gateway)."
  type        = bool
  default     = false
}

variable "apps" {
  description = "Settings for the app-platform stack. All fields optional."
  type = object({
    app_service_enabled                  = optional(bool, false)
    app_service_sku                      = optional(string, "B1")
    app_service_health_check_path        = optional(string)
    app_service_staging_slot_enabled     = optional(bool, false)
    app_service_app_settings             = optional(map(string), {})
    app_service_vnet_integration_enabled = optional(bool, true)

    app_service_runtime = optional(object({
      dotnet_version      = optional(string)
      node_version        = optional(string)
      python_version      = optional(string)
      java_version        = optional(string)
      php_version         = optional(string)
      go_version          = optional(string)
      docker_image_name   = optional(string)
      docker_registry_url = optional(string)
    }), { dotnet_version = "8.0" })

    container_apps_enabled       = optional(bool, false)
    container_apps_internal_only = optional(bool, false)

    container_apps = optional(map(object({
      image  = string
      cpu    = optional(number, 0.5)
      memory = optional(string, "1Gi")

      revision_mode = optional(string, "Single")
      min_replicas  = optional(number, 0)
      max_replicas  = optional(number, 10)

      env              = optional(map(string), {})
      secret_env       = optional(map(string), {})
      command          = optional(list(string))
      args             = optional(list(string))
      workload_profile = optional(string)

      ingress_enabled          = optional(bool, true)
      external_enabled         = optional(bool, true)
      target_port              = optional(number, 8080)
      transport                = optional(string, "auto")
      allow_insecure           = optional(bool, false)
      http_concurrent_requests = optional(number)

      identity_type = optional(string, "SystemAssigned")
      identity_ids  = optional(list(string), [])

      registry_server   = optional(string)
      registry_identity = optional(string, "System")

      liveness_probe_path  = optional(string)
      readiness_probe_path = optional(string)
    })), {})

    application_gateway_enabled  = optional(bool, false)
    application_gateway_waf_mode = optional(string, "Detection")

    function_app_enabled      = optional(bool, false)
    function_app_hosting_plan = optional(string, "consumption")
    function_app_settings     = optional(map(string), {})

    function_app_runtime = optional(object({
      dotnet_version              = optional(string)
      use_dotnet_isolated_runtime = optional(bool)
      node_version                = optional(string)
      python_version              = optional(string)
      java_version                = optional(string)
      powershell_core_version     = optional(string)
      docker_image_name           = optional(string)
      docker_registry_url         = optional(string)
      }), {
      dotnet_version              = "8.0"
      use_dotnet_isolated_runtime = true
    })

    function_app_storage_uses_managed_identity = optional(bool, false)
    function_app_vnet_integration_enabled      = optional(bool, false)
  })
  default = {}
}

variable "data_enabled" {
  description = "Deploy the data platform stack (PostgreSQL, Cosmos DB, Event Hubs)."
  type        = bool
  default     = false
}

variable "data" {
  description = "Settings for the data-platform stack. All fields optional."
  type = object({
    postgresql_enabled                = optional(bool, false)
    postgresql_version                = optional(string, "16")
    postgresql_sku_name               = optional(string, "B_Standard_B1ms")
    postgresql_storage_mb             = optional(number, 32768)
    postgresql_private_access_enabled = optional(bool, true)
    postgresql_high_availability_mode = optional(string)
    postgresql_backup_retention_days  = optional(number, 7)
    postgresql_configurations         = optional(map(string), {})

    postgresql_databases = optional(map(object({
      charset   = optional(string, "UTF8")
      collation = optional(string, "en_US.utf8")
    })), {})

    postgresql_entra_administrator = optional(object({
      object_id      = string
      principal_name = string
      principal_type = optional(string, "Group")
    }))

    cosmosdb_enabled           = optional(bool, false)
    cosmosdb_serverless        = optional(bool, true)
    cosmosdb_consistency_level = optional(string, "Session")

    cosmosdb_databases = optional(map(object({
      throughput               = optional(number)
      autoscale_max_throughput = optional(number)
    })), {})

    cosmosdb_containers = optional(map(object({
      partition_key_paths   = list(string)
      partition_key_version = optional(number, 2)

      throughput               = optional(number)
      autoscale_max_throughput = optional(number)

      default_ttl_seconds = optional(number)
      unique_keys         = optional(list(list(string)), [])
    })), {})

    eventhub_enabled  = optional(bool, false)
    eventhub_sku      = optional(string, "Standard")
    eventhub_capacity = optional(number, 1)

    event_hubs = optional(map(object({
      partition_count   = optional(number, 4)
      message_retention = optional(number, 1)

      consumer_groups = optional(list(string), [])

      capture_enabled             = optional(bool, false)
      capture_storage_account_id  = optional(string)
      capture_blob_container_name = optional(string)
      capture_interval_in_seconds = optional(number, 300)
      capture_size_limit_in_bytes = optional(number, 314572800)
      capture_skip_empty_archives = optional(bool, true)
    })), {})

    private_endpoints_enabled = optional(bool, false)

    service_bus_enabled  = optional(bool, false)
    service_bus_sku      = optional(string, "Standard")
    service_bus_capacity = optional(number, 1)

    service_bus_queues = optional(map(object({
      max_size_in_megabytes = optional(number, 1024)
      default_message_ttl   = optional(string)
      lock_duration         = optional(string, "PT1M")

      max_delivery_count                      = optional(number, 10)
      dead_lettering_on_message_expiration    = optional(bool, true)
      requires_duplicate_detection            = optional(bool, false)
      duplicate_detection_history_time_window = optional(string, "PT10M")
      requires_session                        = optional(bool, false)
      partitioning_enabled                    = optional(bool, false)
      batched_operations_enabled              = optional(bool, true)
      express_enabled                         = optional(bool, false)
    })), {})

    service_bus_topics = optional(map(object({
      max_size_in_megabytes        = optional(number, 1024)
      default_message_ttl          = optional(string)
      requires_duplicate_detection = optional(bool, false)
      partitioning_enabled         = optional(bool, false)
      batched_operations_enabled   = optional(bool, true)

      subscriptions = optional(map(object({
        max_delivery_count                        = optional(number, 10)
        lock_duration                             = optional(string, "PT1M")
        dead_lettering_on_message_expiration      = optional(bool, true)
        dead_lettering_on_filter_evaluation_error = optional(bool, true)
        requires_session                          = optional(bool, false)
        default_message_ttl                       = optional(string)
        sql_filter                                = optional(string)
      })), {})
    })), {})

    redis_enabled            = optional(bool, false)
    redis_sku_name           = optional(string, "Standard")
    redis_family             = optional(string, "C")
    redis_capacity           = optional(number, 1)
    redis_maxmemory_policy   = optional(string, "volatile-lru")
    redis_entra_auth_enabled = optional(bool, false)
  })
  default = {}
}

variable "vms_enabled" {
  description = "Deploy the VM workload stack (Linux VMs, Windows VMs, scale sets)."
  type        = bool
  default     = false
}

variable "vms" {
  description = "Settings for the vm-workload stack. All fields optional except a scale set's admin_ssh_public_key."
  type = object({
    subnet_key = optional(string, "workloads")

    linux_vms = optional(map(object({
      size                 = optional(string, "Standard_B2s")
      zone                 = optional(string)
      admin_username       = optional(string, "azureuser")
      admin_ssh_public_key = optional(string)

      os_disk_storage_account_type = optional(string, "StandardSSD_LRS")
      os_disk_size_gb              = optional(number)

      source_image_reference = optional(object({
        publisher = string
        offer     = string
        sku       = string
        version   = optional(string, "latest")
        }), {
        publisher = "Canonical"
        offer     = "ubuntu-24_04-lts"
        sku       = "server"
        version   = "latest"
      })

      data_disks = optional(map(object({
        size_gb              = number
        lun                  = number
        storage_account_type = optional(string, "StandardSSD_LRS")
        caching              = optional(string, "ReadWrite")
      })), {})

      public_ip_enabled     = optional(bool, false)
      private_ip_address    = optional(string)
      custom_data           = optional(string)
      monitor_agent_enabled = optional(bool, false)
      patch_mode            = optional(string, "ImageDefault")
    })), {})

    windows_vms = optional(map(object({
      size           = optional(string, "Standard_D2s_v5")
      zone           = optional(string)
      admin_username = optional(string, "azureadmin")
      admin_password = optional(string)

      os_disk_storage_account_type = optional(string, "StandardSSD_LRS")
      os_disk_size_gb              = optional(number, 128)

      source_image_reference = optional(object({
        publisher = string
        offer     = string
        sku       = string
        version   = optional(string, "latest")
        }), {
        publisher = "MicrosoftWindowsServer"
        offer     = "WindowsServer"
        sku       = "2022-datacenter-azure-edition"
        version   = "latest"
      })

      data_disks = optional(map(object({
        size_gb              = number
        lun                  = number
        storage_account_type = optional(string, "StandardSSD_LRS")
        caching              = optional(string, "ReadWrite")
      })), {})

      public_ip_enabled     = optional(bool, false)
      private_ip_address    = optional(string)
      timezone              = optional(string, "UTC")
      monitor_agent_enabled = optional(bool, false)
    })), {})

    scale_sets = optional(map(object({
      sku       = optional(string, "Standard_B2s")
      instances = optional(number, 2)
      zones     = optional(list(string), ["1", "2", "3"])

      admin_username       = optional(string, "azureuser")
      admin_ssh_public_key = string

      custom_data  = optional(string)
      upgrade_mode = optional(string, "Manual")

      autoscale_enabled           = optional(bool, false)
      autoscale_min_instances     = optional(number, 2)
      autoscale_max_instances     = optional(number, 6)
      autoscale_out_cpu_threshold = optional(number, 75)
      autoscale_in_cpu_threshold  = optional(number, 25)
    })), {})

    vm_role_assignments = optional(map(object({
      scope                = string
      role_definition_name = string
    })), {})
  })
  default = {}
}
