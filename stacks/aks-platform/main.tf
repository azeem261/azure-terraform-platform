# AKS platform: registry, cluster, and secretless workload identities.
#
# The workload identity wiring is the part worth understanding. For a pod to reach
# Azure without a stored secret, three things must line up:
#   1. The cluster publishes an OIDC issuer (the aks module enables this by default).
#   2. A managed identity has a federated credential naming the exact issuer plus
#      subject "system:serviceaccount:<namespace>:<serviceaccount>".
#   3. The Kubernetes service account carries the azure.workload.identity/client-id
#      annotation with that identity's client ID.
#
# This stack does 1 and 2. Step 3 is a Kubernetes-side change -- take the client IDs
# from the workload_identity_client_ids output and put them in your manifests or Helm
# values. The subject string is matched exactly, so a namespace typo fails with an
# opaque token-exchange error rather than anything helpful.

locals {
  created_registry_ids = var.registry_enabled ? [module.registry[0].id] : []
  attached_acr_ids     = concat(local.created_registry_ids, var.existing_registry_ids)
}

module "registry" {
  source = "../../modules/container-registry"
  count  = var.registry_enabled ? 1 : 0

  name                = var.foundation.names["container_registry"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  sku = var.registry_sku

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "aks" {
  source = "../../modules/aks"

  name                = var.foundation.names["kubernetes_cluster"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  kubernetes_version = var.kubernetes_version
  sku_tier           = var.sku_tier

  default_node_pool     = var.default_node_pool
  additional_node_pools = var.additional_node_pools

  vnet_subnet_id      = var.foundation.subnet_ids[var.node_subnet_key]
  network_plugin_mode = var.network_plugin_mode
  service_cidr        = var.service_cidr
  dns_service_ip      = var.dns_service_ip
  pod_cidr            = var.pod_cidr

  private_cluster_enabled         = var.private_cluster_enabled
  private_dns_zone_id             = var.private_cluster_enabled ? "System" : null
  api_server_authorized_ip_ranges = var.api_server_authorized_ip_ranges

  entra_admin_group_object_ids = var.entra_admin_group_object_ids
  local_account_disabled       = var.local_account_disabled

  keda_enabled               = var.keda_enabled
  web_app_routing_enabled    = var.web_app_routing_enabled
  microsoft_defender_enabled = var.microsoft_defender_enabled

  attached_acr_ids           = local.attached_acr_ids
  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "workload_identity" {
  source   = "../../modules/user-assigned-identity"
  for_each = var.workload_identities

  name                = "id-${each.key}-${var.foundation.names["kubernetes_cluster"]}"
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  role_assignments = each.value.role_assignments

  federated_credentials = {
    kubernetes = {
      issuer  = module.aks.oidc_issuer_url
      subject = "system:serviceaccount:${each.value.namespace}:${each.value.service_account}"
    }
  }
}

# Let the Key Vault CSI driver read secrets, when both the add-on and a vault exist.
module "csi_key_vault_access" {
  source = "../../modules/role-assignment"

  assignments = var.foundation.key_vault_id == null || module.aks.key_vault_secrets_provider_identity_object_id == null ? {} : {
    csi_secrets_user = {
      scope                = var.foundation.key_vault_id
      principal_id         = module.aks.key_vault_secrets_provider_identity_object_id
      role_definition_name = "Key Vault Secrets User"
      principal_type       = "ServicePrincipal"
    }
  }
}
