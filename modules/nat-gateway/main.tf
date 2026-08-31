# NAT gateway for predictable, scalable outbound connectivity.
#
# Why this over the default outbound access Azure gives a subnet: the default is
# being retired, gives you no control over the source IP, and exhausts SNAT ports
# quickly. A NAT gateway gives a stable egress IP (or prefix) that partners can
# allow-list, and 64,512 SNAT ports per attached public IP.
#
# Attach it to subnets via the virtual-network module's subnets[*].nat_gateway_id.
# Note that a subnet cannot use both a NAT gateway and a load balancer outbound rule.

locals {
  use_prefix = var.public_ip_prefix_length != null
}

resource "azurerm_public_ip" "this" {
  count = local.use_prefix ? 0 : var.public_ip_count

  name                = "pip-${var.name}-${count.index + 1}"
  resource_group_name = var.resource_group_name
  location            = var.location
  allocation_method   = "Static"
  sku                 = "Standard"
  zones               = length(var.zones) > 0 ? var.zones : null

  tags = var.tags
}

resource "azurerm_public_ip_prefix" "this" {
  count = local.use_prefix ? 1 : 0

  name                = "ippre-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location
  prefix_length       = var.public_ip_prefix_length
  zones               = length(var.zones) > 0 ? var.zones : null

  tags = var.tags
}

resource "azurerm_nat_gateway" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  sku_name            = "Standard"

  idle_timeout_in_minutes = var.idle_timeout_in_minutes
  zones                   = length(var.zones) > 0 ? var.zones : null

  tags = var.tags
}

resource "azurerm_nat_gateway_public_ip_association" "this" {
  count = local.use_prefix ? 0 : var.public_ip_count

  nat_gateway_id       = azurerm_nat_gateway.this.id
  public_ip_address_id = azurerm_public_ip.this[count.index].id
}

resource "azurerm_nat_gateway_public_ip_prefix_association" "this" {
  count = local.use_prefix ? 1 : 0

  nat_gateway_id      = azurerm_nat_gateway.this.id
  public_ip_prefix_id = azurerm_public_ip_prefix.this[0].id
}
