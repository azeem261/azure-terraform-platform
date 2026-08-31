# Linux VM with NIC, optional data disks, and SSH key handling.
#
# Password authentication is disabled unconditionally -- SSH keys only. If no public
# key is supplied the module generates one, which is convenient for dev but means the
# private key lives in Terraform state, so pass key_vault_id (or supply your own key)
# for anything longer-lived than a scratch box.

locals {
  generate_ssh_key = var.admin_ssh_public_key == null
  ssh_public_key   = local.generate_ssh_key ? tls_private_key.generated[0].public_key_openssh : var.admin_ssh_public_key

  store_key_in_vault = local.generate_ssh_key && var.key_vault_id != null
  identity_enabled   = var.identity_type != "None"
}

resource "tls_private_key" "generated" {
  count = local.generate_ssh_key ? 1 : 0

  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "azurerm_key_vault_secret" "ssh_private_key" {
  count = local.store_key_in_vault ? 1 : 0

  name         = "${var.name}-ssh-private-key"
  value        = tls_private_key.generated[0].private_key_pem
  key_vault_id = var.key_vault_id
  content_type = "application/x-pem-file"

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

resource "azurerm_linux_virtual_machine" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  size                = var.size
  zone                = var.zone
  availability_set_id = var.availability_set_id

  admin_username                  = var.admin_username
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.this.id]
  custom_data                     = var.custom_data == null ? null : base64encode(var.custom_data)
  patch_mode                      = var.patch_mode

  admin_ssh_key {
    username   = var.admin_username
    public_key = local.ssh_public_key
  }

  os_disk {
    caching              = var.os_disk_caching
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
      # Omitting storage_account_uri uses a managed storage account, which needs no
      # storage account of your own and no key management.
      storage_account_uri = null
    }
  }

  tags = var.tags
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
  virtual_machine_id = azurerm_linux_virtual_machine.this.id
  lun                = each.value.lun
  caching            = each.value.caching
}

resource "azurerm_virtual_machine_extension" "monitor_agent" {
  count = var.monitor_agent_enabled ? 1 : 0

  name                       = "AzureMonitorLinuxAgent"
  virtual_machine_id         = azurerm_linux_virtual_machine.this.id
  publisher                  = "Microsoft.Azure.Monitor"
  type                       = "AzureMonitorLinuxAgent"
  type_handler_version       = "1.33"
  auto_upgrade_minor_version = true
  automatic_upgrade_enabled  = true

  tags = var.tags
}
