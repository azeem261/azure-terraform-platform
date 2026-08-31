output "linux_vm_private_ips" {
  description = "Map of Linux VM name to private IP address."
  value       = { for name, vm in module.linux_vm : name => vm.private_ip_address }
}

output "linux_vm_public_ips" {
  description = "Map of Linux VM name to public IP address, null where no public IP was requested."
  value       = { for name, vm in module.linux_vm : name => vm.public_ip_address }
}

output "linux_vm_ssh_key_secret_ids" {
  description = "Map of Linux VM name to the Key Vault secret ID holding its generated private key, null where a key was supplied."
  value       = { for name, vm in module.linux_vm : name => vm.ssh_private_key_secret_id }
}

output "linux_vm_identity_principal_ids" {
  description = "Map of Linux VM name to identity principal ID."
  value       = { for name, vm in module.linux_vm : name => vm.identity_principal_id }
}

output "windows_vm_private_ips" {
  description = "Map of Windows VM name to private IP address."
  value       = { for name, vm in module.windows_vm : name => vm.private_ip_address }
}

output "windows_vm_password_secret_ids" {
  description = "Map of Windows VM name to the Key Vault secret ID holding its generated admin password."
  value       = { for name, vm in module.windows_vm : name => vm.admin_password_secret_id }
}

output "windows_vm_identity_principal_ids" {
  description = "Map of Windows VM name to identity principal ID."
  value       = { for name, vm in module.windows_vm : name => vm.identity_principal_id }
}

output "scale_set_ids" {
  description = "Map of scale set name to resource ID."
  value       = { for name, scale_set in module.scale_set : name => scale_set.id }
}

output "bastion_connect_commands" {
  description = "Ready-to-run commands to reach each Linux VM through Bastion with your own SSH client."
  value = {
    for name, vm in module.linux_vm :
    name => "az network bastion ssh --name <bastion-name> --resource-group ${var.foundation.resource_group_name} --target-resource-id ${vm.id} --auth-type ssh-key --username ${vm.admin_username} --ssh-key <path-to-private-key>"
  }
}
