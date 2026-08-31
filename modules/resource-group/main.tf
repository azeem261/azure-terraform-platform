# Resource group, optionally protected by a CanNotDelete lock.

resource "azurerm_resource_group" "this" {
  name     = var.name
  location = var.location
  tags     = var.tags
}

resource "azurerm_management_lock" "delete" {
  count = var.delete_lock_enabled ? 1 : 0

  name       = "${var.name}-delete-lock"
  scope      = azurerm_resource_group.this.id
  lock_level = "CanNotDelete"
  notes      = var.delete_lock_notes
}
