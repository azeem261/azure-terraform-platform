# AKS cluster with Entra ID integration, workload identity, and ACR attachment.
#
# Opinionated defaults worth knowing about:
#   - Azure CNI Overlay: pod IPs come from pod_cidr, not your VNet, so you stop
#     needing enormous subnets to run a few thousand pods.
#   - Workload identity and the OIDC issuer are on: pods authenticate to Azure with
#     federated tokens rather than secrets you have to rotate.
#   - ACR access is granted by role assignment on the kubelet identity, which is what
#     `az aks update --attach-acr` does under the hood. Doing it here keeps it in
#     state instead of being invisible drift.
#
# The ignore_changes on node counts matters: with auto_scaling_enabled the cluster
# autoscaler owns the live count, so without it every plan after a scaling event
# would show a spurious change and try to undo the autoscaler.

locals {
  dns_prefix = coalesce(var.dns_prefix, var.name)

  identity_ids     = length(var.identity_ids) > 0 ? var.identity_ids : null
  entra_rbac_used  = length(var.entra_admin_group_object_ids) > 0 || var.azure_rbac_enabled
  monitoring_on    = var.log_analytics_workspace_id != null
  defender_enabled = var.microsoft_defender_enabled && local.monitoring_on

  # Overlay mode allocates pod IPs from pod_cidr; node-subnet mode must not set it.
  pod_cidr = var.network_plugin_mode == "overlay" ? var.pod_cidr : null

  workload_autoscaler_used = var.keda_enabled || var.vertical_pod_autoscaler_enabled
}

resource "azurerm_kubernetes_cluster" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  dns_prefix          = var.private_cluster_enabled ? null : local.dns_prefix
  kubernetes_version  = var.kubernetes_version
  sku_tier            = var.sku_tier

  dns_prefix_private_cluster = var.private_cluster_enabled ? local.dns_prefix : null

  automatic_upgrade_channel = var.automatic_upgrade_channel == "none" ? null : var.automatic_upgrade_channel
  node_os_upgrade_channel   = var.node_os_upgrade_channel

  private_cluster_enabled = var.private_cluster_enabled
  private_dns_zone_id     = var.private_cluster_enabled ? var.private_dns_zone_id : null

  role_based_access_control_enabled = true
  local_account_disabled            = var.local_account_disabled
  oidc_issuer_enabled               = var.oidc_issuer_enabled
  workload_identity_enabled         = var.workload_identity_enabled
  azure_policy_enabled              = var.azure_policy_enabled
  run_command_enabled               = var.run_command_enabled
  cost_analysis_enabled             = var.cost_analysis_enabled
  image_cleaner_enabled             = var.image_cleaner_enabled

  default_node_pool {
    name       = var.default_node_pool.name
    vm_size    = var.default_node_pool.vm_size
    node_count = var.default_node_pool.node_count

    auto_scaling_enabled = var.default_node_pool.auto_scaling_enabled
    min_count            = var.default_node_pool.auto_scaling_enabled ? var.default_node_pool.min_count : null
    max_count            = var.default_node_pool.auto_scaling_enabled ? var.default_node_pool.max_count : null

    zones           = var.default_node_pool.zones
    vnet_subnet_id  = var.vnet_subnet_id
    pod_subnet_id   = var.pod_subnet_id
    os_disk_size_gb = var.default_node_pool.os_disk_size_gb
    os_disk_type    = var.default_node_pool.os_disk_type
    os_sku          = var.default_node_pool.os_sku
    max_pods        = var.default_node_pool.max_pods
    node_labels     = var.default_node_pool.node_labels

    only_critical_addons_enabled = var.default_node_pool.only_critical_addons_enabled
    temporary_name_for_rotation  = var.default_node_pool.temporary_name_for_rotation

    upgrade_settings {
      max_surge = "33%"
    }

    tags = var.tags
  }

  identity {
    type         = var.identity_type
    identity_ids = var.identity_type == "UserAssigned" ? local.identity_ids : null
  }

  network_profile {
    network_plugin      = var.network_plugin
    network_plugin_mode = var.network_plugin_mode
    network_policy      = var.network_policy
    network_data_plane  = var.network_data_plane
    service_cidr        = var.service_cidr
    dns_service_ip      = var.dns_service_ip
    pod_cidr            = local.pod_cidr
    outbound_type       = var.outbound_type
    load_balancer_sku   = var.load_balancer_sku
  }

  dynamic "azure_active_directory_role_based_access_control" {
    for_each = local.entra_rbac_used ? [1] : []

    content {
      admin_group_object_ids = var.entra_admin_group_object_ids
      azure_rbac_enabled     = var.azure_rbac_enabled
    }
  }

  dynamic "api_server_access_profile" {
    for_each = length(var.api_server_authorized_ip_ranges) > 0 ? [1] : []

    content {
      authorized_ip_ranges = var.api_server_authorized_ip_ranges
    }
  }

  dynamic "oms_agent" {
    for_each = local.monitoring_on ? [1] : []

    content {
      log_analytics_workspace_id      = var.log_analytics_workspace_id
      msi_auth_for_monitoring_enabled = true
    }
  }

  dynamic "microsoft_defender" {
    for_each = local.defender_enabled ? [1] : []

    content {
      log_analytics_workspace_id = var.log_analytics_workspace_id
    }
  }

  dynamic "key_vault_secrets_provider" {
    for_each = var.key_vault_secrets_provider_enabled ? [1] : []

    content {
      secret_rotation_enabled  = true
      secret_rotation_interval = var.secret_rotation_interval
    }
  }

  dynamic "workload_autoscaler_profile" {
    for_each = local.workload_autoscaler_used ? [1] : []

    content {
      keda_enabled                    = var.keda_enabled
      vertical_pod_autoscaler_enabled = var.vertical_pod_autoscaler_enabled
    }
  }

  dynamic "web_app_routing" {
    for_each = var.web_app_routing_enabled ? [1] : []

    content {
      dns_zone_ids = var.web_app_routing_dns_zone_ids
    }
  }

  dynamic "maintenance_window_auto_upgrade" {
    for_each = var.maintenance_window_auto_upgrade == null ? [] : [var.maintenance_window_auto_upgrade]

    content {
      frequency   = maintenance_window_auto_upgrade.value.frequency
      interval    = maintenance_window_auto_upgrade.value.interval
      day_of_week = maintenance_window_auto_upgrade.value.day_of_week
      start_time  = maintenance_window_auto_upgrade.value.start_time
      duration    = maintenance_window_auto_upgrade.value.duration
      utc_offset  = maintenance_window_auto_upgrade.value.utc_offset
    }
  }

  tags = var.tags

  lifecycle {
    # The cluster autoscaler owns the live node count.
    ignore_changes = [default_node_pool[0].node_count]
  }
}

resource "azurerm_kubernetes_cluster_node_pool" "this" {
  for_each = var.additional_node_pools

  name                  = each.key
  kubernetes_cluster_id = azurerm_kubernetes_cluster.this.id
  vm_size               = each.value.vm_size
  node_count            = each.value.node_count

  auto_scaling_enabled = each.value.auto_scaling_enabled
  min_count            = each.value.auto_scaling_enabled ? each.value.min_count : null
  max_count            = each.value.auto_scaling_enabled ? each.value.max_count : null

  zones           = each.value.zones
  vnet_subnet_id  = var.vnet_subnet_id
  pod_subnet_id   = var.pod_subnet_id
  os_type         = each.value.os_type
  os_sku          = each.value.os_sku
  os_disk_size_gb = each.value.os_disk_size_gb
  os_disk_type    = each.value.os_disk_type
  max_pods        = each.value.max_pods
  mode            = each.value.mode

  priority        = each.value.priority
  eviction_policy = each.value.priority == "Spot" ? coalesce(each.value.eviction_policy, "Delete") : null
  spot_max_price  = each.value.priority == "Spot" ? coalesce(each.value.spot_max_price, -1) : null

  # Spot pools carry Azure's own taint; surface it as a label too so scheduling rules
  # can select them without relying on the implicit taint alone.
  node_labels = each.value.priority == "Spot" ? merge(each.value.node_labels, { "kubernetes.azure.com/scalesetpriority" = "spot" }) : each.value.node_labels
  node_taints = each.value.node_taints

  temporary_name_for_rotation = coalesce(each.value.temporary_name_for_rotation, "${substr(each.key, 0, 8)}tmp")

  upgrade_settings {
    max_surge = "33%"
  }

  tags = var.tags

  lifecycle {
    ignore_changes = [node_count]
  }
}

# Equivalent of `az aks update --attach-acr`, kept in Terraform state so it is
# visible and reviewable rather than a one-off CLI action nobody remembers.
resource "azurerm_role_assignment" "acr_pull" {
  for_each = toset(var.attached_acr_ids)

  scope                            = each.value
  role_definition_name             = "AcrPull"
  principal_id                     = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.monitoring_on ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_kubernetes_cluster.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  # kube-audit is high volume and expensive; kube-audit-admin covers the
  # write operations that matter for security review at a fraction of the ingest.
  enabled_log {
    category = "kube-apiserver"
  }

  enabled_log {
    category = "kube-controller-manager"
  }

  enabled_log {
    category = "kube-audit-admin"
  }

  enabled_log {
    category = "cluster-autoscaler"
  }

  enabled_log {
    category = "guard"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
