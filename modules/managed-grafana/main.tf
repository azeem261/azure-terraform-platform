# Azure Managed Grafana.
#
# The thing that catches people: a freshly created workspace shows no data, and it
# looks like a Grafana problem. It is almost always RBAC. Grafana queries Azure Monitor
# using its own managed identity, so that identity needs Monitoring Reader on whatever
# you want to chart. Pass monitor_reader_scopes and this module grants it.
#
# The second gotcha is access to Grafana itself. Contributor on the Azure resource lets
# you manage the workspace but does NOT let you open a dashboard -- that needs one of
# the Grafana Admin / Editor / Viewer data-plane roles, granted below.

locals {
  identity_enabled = var.identity_type != "None"

  # Grafana data-plane roles, flattened into one map for a single resource.
  grafana_role_grants = merge(
    {
      for index, principal_id in var.grafana_admin_principal_ids :
      "admin-${index}" => { principal_id = principal_id, role = "Grafana Admin" }
    },
    {
      for index, principal_id in var.grafana_editor_principal_ids :
      "editor-${index}" => { principal_id = principal_id, role = "Grafana Editor" }
    },
    {
      for index, principal_id in var.grafana_viewer_principal_ids :
      "viewer-${index}" => { principal_id = principal_id, role = "Grafana Viewer" }
    },
  )
}

resource "azurerm_dashboard_grafana" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location

  grafana_major_version = var.grafana_major_version
  sku                   = var.sku

  # Zone redundancy is Standard-only and fixed at creation.
  zone_redundancy_enabled = var.sku == "Standard" ? var.zone_redundancy_enabled : false

  public_network_access_enabled     = var.public_network_access_enabled
  api_key_enabled                   = var.api_key_enabled
  deterministic_outbound_ip_enabled = var.deterministic_outbound_ip_enabled

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  dynamic "azure_monitor_workspace_integrations" {
    for_each = var.azure_monitor_workspace_ids

    content {
      resource_id = azure_monitor_workspace_integrations.value
    }
  }

  dynamic "smtp" {
    for_each = var.smtp == null ? [] : [var.smtp]

    content {
      enabled          = true
      host             = smtp.value.host
      from_address     = smtp.value.from_address
      from_name        = smtp.value.from_name
      user             = smtp.value.user
      password         = smtp.value.password
      start_tls_policy = smtp.value.start_tls_policy

      verification_skip_enabled = smtp.value.verification_skip_enabled
    }
  }

  tags = var.tags
}

# Without this, Grafana renders empty panels and gives no clue why.
resource "azurerm_role_assignment" "monitor_reader" {
  for_each = toset(var.monitor_reader_scopes)

  scope                            = each.value
  role_definition_name             = "Monitoring Reader"
  principal_id                     = azurerm_dashboard_grafana.this.identity[0].principal_id
  principal_type                   = "ServicePrincipal"
  skip_service_principal_aad_check = true
}

# Data-plane access for humans. Contributor on the resource is not enough to open a
# dashboard; these are the roles that actually grant Grafana access.
resource "azurerm_role_assignment" "grafana_access" {
  for_each = local.grafana_role_grants

  scope                = azurerm_dashboard_grafana.this.id
  role_definition_name = each.value.role
  principal_id         = each.value.principal_id
}
