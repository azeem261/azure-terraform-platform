# Azure Bastion: browser and native-client access to VMs with no public IPs.
#
# Pair this with public_ip_enabled = false on every VM module. The subnet passed in
# must be named AzureBastionSubnet and be at least /26 -- both are hard Azure
# requirements, not conventions, and the error messages when you get them wrong are
# unhelpful.

locals {
  # Features gated behind Standard SKU or above. Passing them on Basic fails the apply.
  advanced_features_available = contains(["Standard", "Premium"], var.sku)
}

resource "azurerm_public_ip" "this" {
  name                = "pip-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = length(var.zones) > 0 ? var.zones : null

  tags = var.tags
}

resource "azurerm_bastion_host" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku                 = var.sku

  copy_paste_enabled     = var.copy_paste_enabled
  file_copy_enabled      = local.advanced_features_available ? var.file_copy_enabled : false
  tunneling_enabled      = local.advanced_features_available ? var.tunneling_enabled : false
  ip_connect_enabled     = local.advanced_features_available ? var.ip_connect_enabled : false
  shareable_link_enabled = local.advanced_features_available ? var.shareable_link_enabled : false
  scale_units            = local.advanced_features_available ? var.scale_units : null

  session_recording_enabled = var.sku == "Premium" ? var.session_recording_enabled : false

  ip_configuration {
    name                 = "configuration"
    subnet_id            = var.subnet_id
    public_ip_address_id = azurerm_public_ip.this.id
  }

  tags = var.tags
}
