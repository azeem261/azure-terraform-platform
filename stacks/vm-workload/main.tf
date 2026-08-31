# VM workload: Linux VMs, Windows VMs and scale sets on the foundation network.
#
# All three default to no public IP. Access them through Bastion, which you enable in
# the foundation with bastion_enabled = true. Generated SSH keys and Windows
# passwords are written to the platform Key Vault so operators have a supported way to
# retrieve them rather than reading Terraform state.

locals {
  subnet_id = var.foundation.subnet_ids[var.subnet_key]

  # Every VM identity gets the same set of grants. Keys combine the VM name and the
  # grant name so they stay unique and stable.
  vm_identity_grants = merge([
    for vm_name, principal_id in merge(
      { for name, vm in module.linux_vm : name => vm.identity_principal_id },
      { for name, vm in module.windows_vm : name => vm.identity_principal_id },
      ) : {
      for grant_name, grant in var.vm_role_assignments :
      "${vm_name}-${grant_name}" => {
        scope                = grant.scope
        principal_id         = principal_id
        role_definition_name = grant.role_definition_name
        principal_type       = "ServicePrincipal"
      }
    } if principal_id != null
  ]...)
}

module "linux_vm" {
  source   = "../../modules/linux-vm"
  for_each = var.linux_vms

  name                = each.key
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  size      = each.value.size
  zone      = each.value.zone
  subnet_id = local.subnet_id

  admin_username       = each.value.admin_username
  admin_ssh_public_key = each.value.admin_ssh_public_key
  key_vault_id         = var.foundation.key_vault_id

  os_disk_storage_account_type = each.value.os_disk_storage_account_type
  os_disk_size_gb              = each.value.os_disk_size_gb
  source_image_reference       = each.value.source_image_reference
  data_disks                   = each.value.data_disks

  public_ip_enabled  = each.value.public_ip_enabled
  private_ip_address = each.value.private_ip_address
  custom_data        = each.value.custom_data
  patch_mode         = each.value.patch_mode

  monitor_agent_enabled = each.value.monitor_agent_enabled
}

module "windows_vm" {
  source   = "../../modules/windows-vm"
  for_each = var.windows_vms

  name                = each.key
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  size      = each.value.size
  zone      = each.value.zone
  subnet_id = local.subnet_id

  admin_username = each.value.admin_username
  admin_password = each.value.admin_password
  key_vault_id   = var.foundation.key_vault_id

  os_disk_storage_account_type = each.value.os_disk_storage_account_type
  os_disk_size_gb              = each.value.os_disk_size_gb
  source_image_reference       = each.value.source_image_reference
  data_disks                   = each.value.data_disks

  public_ip_enabled  = each.value.public_ip_enabled
  private_ip_address = each.value.private_ip_address
  timezone           = each.value.timezone

  monitor_agent_enabled = each.value.monitor_agent_enabled
}

module "scale_set" {
  source   = "../../modules/vm-scale-set"
  for_each = var.scale_sets

  name                = each.key
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  sku       = each.value.sku
  instances = each.value.instances
  zones     = each.value.zones
  subnet_id = local.subnet_id

  admin_username       = each.value.admin_username
  admin_ssh_public_key = each.value.admin_ssh_public_key

  custom_data  = each.value.custom_data
  upgrade_mode = each.value.upgrade_mode

  autoscale_enabled           = each.value.autoscale_enabled
  autoscale_min_instances     = each.value.autoscale_min_instances
  autoscale_max_instances     = each.value.autoscale_max_instances
  autoscale_out_cpu_threshold = each.value.autoscale_out_cpu_threshold
  autoscale_in_cpu_threshold  = each.value.autoscale_in_cpu_threshold
}

module "vm_grants" {
  source = "../../modules/role-assignment"

  assignments = local.vm_identity_grants
}
