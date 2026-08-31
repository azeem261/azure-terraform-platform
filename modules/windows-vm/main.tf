# Windows VM with NIC, optional data disks, and password handling.
#
# A generated password lands in Terraform state, so treat the state backend as the
# secret store it actually is, and pass key_vault_id to give operators a supported
# way to retrieve the password. Better still, join the VM to Entra ID and stop
# relying on a local admin account at all.

locals {
  generate_password = var.admin_password == null
  admin_password    = local.generate_password ? random_password.generated[0].result : var.admin_password

  store_password_in_vault = local.generate_password && var.key_vault_id != null
  identity_enabled        = var.identity_type != "None"
}

resource "random_password" "generated" {
  count = local.generate_password ? 1 : 0

  length      = 24
  special     = true
  upper       = true
  lower       = true
  numeric     = true
  min_upper   = 2
  min_lower   = 2
  min_numeric = 2
  min_special = 2
  # Restricted set: Azure rejects several punctuation characters in Windows passwords.
  override_special = "#%*+-=?@_"
}

resource "azurerm_key_vault_secret" "admin_password" {
  count = local.store_password_in_vault ? 1 : 0

  name         = "${var.name}-admin-password"
  value        = random_password.generated[0].result
  key_vault_id = var.key_vault_id
  content_type = "text/plain"

  tags = var.tags
}

resource "azurerm_public_ip" "this" {
  count = var.public_ip_enabled ? 1 : 0

  name                = "pip-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = var.zone == null ? null : [var.zone]

  tags = var.tags
}

resource "azurerm_network_interface" "this" {
  name                = "nic-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location

  ip_configuration {
    name                          = "internal"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = var.private_ip_address == null ? "Dynamic" : "Static"
    private_ip_address            = var.private_ip_address
    public_ip_address_id          = var.public_ip_enabled ? azurerm_public_ip.this[0].id : null
  }

  tags = var.tags
}

resource "azurerm_windows_virtual_machine" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  size                = var.size
  zone                = var.zone
  availability_set_id = var.availability_set_id

  admin_username        = var.admin_username
  admin_password        = local.admin_password
  network_interface_ids = [azurerm_network_interface.this.id]
  timezone              = var.timezone
  patch_mode            = var.patch_mode
  hotpatching_enabled   = var.hotpatching_enabled

  os_disk {
    caching              = "ReadWrite"
    storage_account_type = var.os_disk_storage_account_type
    disk_size_gb         = var.os_disk_size_gb
  }

  source_image_id = var.source_image_id

  dynamic "source_image_reference" {
    for_each = var.source_image_id == null ? [var.source_image_reference] : []

    content {
      publisher = source_image_reference.value.publisher
      offer     = source_image_reference.value.offer
      sku       = source_image_reference.value.sku
      version   = source_image_reference.value.version
    }
  }

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = var.identity_type
      identity_ids = length(var.identity_ids) > 0 ? var.identity_ids : null
    }
  }

  dynamic "boot_diagnostics" {
    for_each = var.boot_diagnostics_enabled ? [1] : []

    content {
      storage_account_uri = null
    }
  }

  tags = var.tags

  lifecycle {
    # Rotating the admin password out of band should not force VM replacement.
    ignore_changes = [admin_password]
  }
}

resource "azurerm_managed_disk" "data" {
  for_each = var.data_disks

  name                 = "disk-${var.name}-${each.key}"
  resource_group_name  = var.resource_group_name
  location             = var.location
  storage_account_type = each.value.storage_account_type
  create_option        = "Empty"
  disk_size_gb         = each.value.size_gb
  zone                 = var.zone

  tags = var.tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "data" {
  for_each = var.data_disks

  managed_disk_id    = azurerm_managed_disk.data[each.key].id
  virtual_machine_id = azurerm_windows_virtual_machine.this.id
  lun                = each.value.lun
  caching            = each.value.caching
}

resource "azurerm_virtual_machine_extension" "monitor_agent" {
  count = var.monitor_agent_enabled ? 1 : 0

  name                       = "AzureMonitorWindowsAgent"
  virtual_machine_id         = azurerm_windows_virtual_machine.this.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorWindowsAgent"
  type_handler_version       = "1.24"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true

  tags = var.tags
}
