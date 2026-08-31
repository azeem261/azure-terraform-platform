# Container Apps environment plus a map of apps.
#
# Container Apps sits between App Service and AKS: you get scale-to-zero, revisions
# and managed ingress without owning a cluster. The trade is less control -- no
# DaemonSets, no custom admission control, no node access.
#
# Secrets are declared at the app level (Container Apps has no true environment-level
# secret store), so var.secrets is projected into every app that references a name
# from it via secret_env.

locals {
  secret_names = nonsensitive(keys(var.secrets))
}

resource "azurerm_container_app_environment" "this" {
  name                = var.environment_name
  resource_group_name = var.resource_group_name
  location            = var.location

  log_analytics_workspace_id     = var.log_analytics_workspace_id
  infrastructure_subnet_id       = var.infrastructure_subnet_id
  internal_load_balancer_enabled = var.infrastructure_subnet_id == null ? false : var.internal_load_balancer_enabled
  zone_redundancy_enabled        = var.infrastructure_subnet_id == null ? false : var.zone_redundancy_enabled

  dynamic "workload_profile" {
    for_each = var.workload_profiles

    content {
      name                  = workload_profile.key
      workload_profile_type = workload_profile.value.workload_profile_type
      minimum_count         = workload_profile.value.minimum_count
      maximum_count         = workload_profile.value.maximum_count
    }
  }

  tags = var.tags
}

resource "azurerm_container_app" "this" {
  for_each = var.apps

  name                         = each.key
  resource_group_name          = var.resource_group_name
  container_app_environment_id = azurerm_container_app_environment.this.id
  revision_mode                = each.value.revision_mode
  workload_profile_name        = each.value.workload_profile

  template {
    min_replicas = each.value.min_replicas
    max_replicas = each.value.max_replicas

    container {
      name    = each.key
      image   = each.value.image
      cpu     = each.value.cpu
      memory  = each.value.memory
      command = each.value.command
      args    = each.value.args

      dynamic "env" {
        for_each = each.value.env

        content {
          name  = env.key
          value = env.value
        }
      }

      # secret_env maps an env var name to the name of a declared secret.
      dynamic "env" {
        for_each = each.value.secret_env

        content {
          name        = env.key
          secret_name = env.value
        }
      }

      dynamic "liveness_probe" {
        for_each = each.value.liveness_probe_path == null ? [] : [each.value.liveness_probe_path]

        content {
          transport = "HTTP"
          port      = each.value.target_port
          path      = liveness_probe.value
        }
      }

      dynamic "readiness_probe" {
        for_each = each.value.readiness_probe_path == null ? [] : [each.value.readiness_probe_path]

        content {
          transport = "HTTP"
          port      = each.value.target_port
          path      = readiness_probe.value
        }
      }
    }

    dynamic "http_scale_rule" {
      for_each = each.value.http_concurrent_requests == null ? [] : [each.value.http_concurrent_requests]

      content {
        name                = "http-requests"
        concurrent_requests = http_scale_rule.value
      }
    }
  }

  dynamic "ingress" {
    for_each = each.value.ingress_enabled ? [1] : []

    content {
      external_enabled           = each.value.external_enabled
      target_port                = each.value.target_port
      transport                  = each.value.transport
      allow_insecure_connections = each.value.allow_insecure

      traffic_weight {
        percentage      = 100
        latest_revision = true
      }
    }
  }

  dynamic "identity" {
    for_each = each.value.identity_type == "None" ? [] : [1]

    content {
      type         = each.value.identity_type
      identity_ids = length(each.value.identity_ids) > 0 ? each.value.identity_ids : null
    }
  }

  dynamic "registry" {
    for_each = each.value.registry_server == null ? [] : [each.value.registry_server]

    content {
      server   = registry.value
      identity = each.value.registry_identity
    }
  }

  dynamic "secret" {
    for_each = local.secret_names

    content {
      name  = secret.value
      value = var.secrets[secret.value]
    }
  }

  tags = var.tags
}
