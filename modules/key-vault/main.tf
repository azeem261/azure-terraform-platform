# Key Vault with RBAC data-plane authorisation, firewall rules and audit logging.
#
# Two gotchas this module is shaped around:
#   1. With RBAC authorisation, the identity running Terraform needs the Key Vault
#      Administrator role before it can write secrets. Set
#      grant_current_principal_admin = true so one apply can do both -- the
#      dependency below forces the grant to land first.
#   2. RBAC role propagation is eventually consistent. The time_sleep guard
#      absorbs the few seconds that would otherwise surface as a 403 on first apply.

data "azurerm_client_config" "current" {}

locals {
  tenant_id = coalesce(var.tenant_id, data.azurerm_client_config.current.tenant_id)

  # Only emit the network_acls block when the caller actually wants restrictions;
  # an Allow default action with no rules is the same as having no block at all.
  network_acls_required = (
    var.network_acls_default_action == "Deny" ||
    length(var.allowed_ip_rules) > 0 ||
    length(var.allowed_subnet_ids) > 0
  )

  diagnostics_enabled = var.log_analytics_workspace_id != null
}

resource "azurerm_key_vault" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  tenant_id           = local.tenant_id
  sku_name            = var.sku_name

  rbac_authorization_enabled = var.rbac_authorization_enabled
  purge_protection_enabled   = var.purge_protection_enabled
  soft_delete_retention_days = var.soft_delete_retention_days

  enabled_for_disk_encryption     = var.enabled_for_disk_encryption
  enabled_for_deployment          = var.enabled_for_deployment
  enabled_for_template_deployment = var.enabled_for_template_deployment
  public_network_access_enabled   = var.public_network_access_enabled

  dynamic "network_acls" {
    for_each = local.network_acls_required ? [1] : []

    content {
      default_action             = var.network_acls_default_action
      bypass                     = var.network_acls_bypass
      ip_rules                   = var.allowed_ip_rules
      virtual_network_subnet_ids = var.allowed_subnet_ids
    }
  }

  tags = var.tags
}

resource "azurerm_role_assignment" "this" {
  for_each = var.role_assignments

  scope                = azurerm_key_vault.this.id
  role_definition_name = each.value.role_definition_name
  principal_id         = each.value.principal_id
  principal_type       = each.value.principal_type
}

resource "azurerm_role_assignment" "current_principal_admin" {
  count = var.grant_current_principal_admin ? 1 : 0

  scope                = azurerm_key_vault.this.id
  role_definition_name = "Key Vault Administrator"
  principal_id         = data.azurerm_client_config.current.object_id
}

# Absorb RBAC propagation delay before the provider attempts data-plane writes.
resource "time_sleep" "rbac_propagation" {
  count = var.grant_current_principal_admin && length(nonsensitive(keys(var.secrets))) > 0 ? 1 : 0

  depends_on      = [azurerm_role_assignment.current_principal_admin]
  create_duration = "30s"
}

# for_each cannot take a sensitive value, so iterate the (non-sensitive) key set
# and look each value up by key -- that keeps the secret values themselves sensitive.
resource "azurerm_key_vault_secret" "this" {
  for_each = toset(nonsensitive(keys(var.secrets)))

  name            = each.key
  value           = var.secrets[each.key].value
  key_vault_id    = azurerm_key_vault.this.id
  content_type    = var.secrets[each.key].content_type
  expiration_date = var.secrets[each.key].expiration_date

  tags = var.tags

  depends_on = [
    azurerm_role_assignment.current_principal_admin,
    time_sleep.rbac_propagation,
  ]
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = local.diagnostics_enabled ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_key_vault.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "AuditEvent"
  }

  enabled_log {
    category = "AzurePolicyEvaluationDetails"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
