# Standalone Linux VM: modules used directly, no stacks, no environment scaffolding.
#
# This exists to prove the modules are liftable. Everything a module needs is passed
# in explicitly, so nothing here depends on the rest of the repo.

terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0, < 5.0"
    }
    tls = {
      source  = "hashicorp/tls"
      version = ">= 4.0"
    }
  }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  features {}
}

variable "subscription_id" {
  description = "Target Azure subscription ID."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
  default     = "westeurope"
}

variable "name_prefix" {
  description = "Prefix for the resources this example creates."
  type        = string
  default     = "tfexample"
}

locals {
  tags = {
    purpose   = "standalone-example"
    managedBy = "terraform"
  }
}

module "resource_group" {
  source = "../../modules/resource-group"

  name     = "rg-${var.name_prefix}"
  location = var.location
  tags     = local.tags
}

module "network" {
  source = "../../modules/virtual-network"

  name                = "vnet-${var.name_prefix}"
  resource_group_name = module.resource_group.name
  location            = var.location
  tags                = local.tags

  address_space = ["10.99.0.0/16"]

  subnets = {
    workloads = {
      address_prefixes = ["10.99.1.0/24"]
    }
  }
}

module "vm" {
  source = "../../modules/linux-vm"

  name                = "vm-${var.name_prefix}"
  resource_group_name = module.resource_group.name
  location            = var.location
  tags                = local.tags

  size      = "Standard_B2s"
  subnet_id = module.network.subnet_ids["workloads"]

  # No key supplied, so the module generates one and exposes the private key as a
  # sensitive output. Fine for a scratch box; supply your own for anything lasting.
  admin_ssh_public_key = null

  # Deliberately no public IP. Reach it via Bastion or a peered network.
  public_ip_enabled = false
}

output "vm_private_ip" {
  description = "Private IP of the VM."
  value       = module.vm.private_ip_address
}

output "admin_username" {
  description = "Admin username on the VM."
  value       = module.vm.admin_username
}

output "ssh_private_key_pem" {
  description = "Generated private key. Retrieve with: terraform output -raw ssh_private_key_pem"
  value       = module.vm.ssh_private_key_pem
  sensitive   = true
}
