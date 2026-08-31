# linux-vm

Linux VM with NIC, optional data disks, and SSH key handling.

Password authentication is disabled unconditionally -- SSH keys only. If no public
key is supplied the module generates one, which is convenient for dev but means the
private key lives in Terraform state, so pass key_vault_id (or supply your own key)
for anything longer-lived than a scratch box.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/linux-vm"

  location = "..."
  name = "..."
  resource_group_name = "..."
  subnet_id = "..."
}
```

## Resources

- `azurerm_key_vault_secret`
- `azurerm_linux_virtual_machine`
- `azurerm_managed_disk`
- `azurerm_network_interface`
- `azurerm_public_ip`
- `azurerm_virtual_machine_data_disk_attachment`
- `azurerm_virtual_machine_extension`
- `tls_private_key`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Azure region. |
| `name` | `string` | Virtual machine name. Linux hostnames are limited to 64 chars; keep it under 15 for cross-tool sanity. |
| `resource_group_name` | `string` | Resource group to create the VM and its NIC in. |
| `subnet_id` | `string` | Subnet to attach the primary NIC to. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `admin_ssh_public_key` | `string` | `null` | OpenSSH public key for the admin user. Leave null to have Terraform generate a key pair -- the private key is then exposed as a sensitive output and, if key_vault_id is set, stored as a secret. |
| `admin_username` | `string` | `azureuser` | Admin user created on the VM. Azure rejects reserved names such as admin and root. |
| `availability_set_id` | `string` | `null` | Availability set to place the VM in. Mutually exclusive with zone. |
| `boot_diagnostics_enabled` | `bool` | `true` | Enable boot diagnostics using a managed storage account, so you can read the serial console when a VM will not boot. |
| `custom_data` | `string` | `null` | Cloud-init or shell script content for first boot. Pass the raw text; the module base64-encodes it. |
| `data_disks` | `map(object({ size_gb = number lun = n...` | `{}` | Managed data disks to create and attach, keyed by a logical name. LUNs must be unique within the VM. |
| `identity_ids` | `list(string)` | `[]` | User-assigned identity IDs, required when identity_type includes UserAssigned. |
| `identity_type` | `string` | `SystemAssigned` | Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None. |
| `key_vault_id` | `string` | `null` | Key Vault to store a generated SSH private key in. Only used when admin_ssh_public_key is null. Requires the Terraform identity to hold Key Vault Secrets Officer or higher. |
| `monitor_agent_enabled` | `bool` | `false` | Install the Azure Monitor Linux Agent extension. Pair with a data collection rule association to actually ship logs. |
| `os_disk_caching` | `string` | `ReadWrite` | OS disk host caching: None, ReadOnly, or ReadWrite. |
| `os_disk_size_gb` | `number` | `null` | OS disk size in GB. Leave null to use the image default. |
| `os_disk_storage_account_type` | `string` | `StandardSSD_LRS` | OS disk type: Standard_LRS, StandardSSD_LRS, Premium_LRS, or Premium_ZRS. |
| `patch_mode` | `string` | `ImageDefault` | Guest patching mode: ImageDefault or AutomaticByPlatform. AutomaticByPlatform hands OS patching to Azure. |
| `private_ip_address` | `string` | `null` | Static private IP to assign. Leave null for dynamic allocation. |
| `public_ip_enabled` | `bool` | `false` | Attach a public IP to the VM. Keep false and reach the VM through Bastion or a private path -- a public IP on a VM is the single most common way Azure estates get compromised. |
| `size` | `string` | `Standard_B2s` | VM size, e.g. Standard_B2s for dev, Standard_D4s_v5 for general workloads. |
| `source_image_id` | `string` | `null` | Custom image or shared image gallery version ID. Takes precedence over source_image_reference when set. |
| `source_image_reference` | `object({ publisher = string offer = s...` | `{ publisher = "Canonical" o...` | Marketplace image to deploy. Defaults to Ubuntu 24.04 LTS. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |
| `zone` | `string` | `null` | Availability zone ("1", "2", "3"). Leave null for regional (no zone) placement. |

## Outputs

| Name | Description |
|---|---|
| `admin_username` | Admin username configured on the VM. |
| `id` | Virtual machine resource ID. |
| `identity_principal_id` | Principal ID of the VM system-assigned identity, or null when it has none. Use this in role assignments. |
| `name` | Virtual machine name. |
| `network_interface_id` | Primary NIC resource ID. |
| `private_ip_address` | Primary private IP address of the VM. |
| `public_ip_address` | Public IP address, or null when public_ip_enabled is false. |
| `ssh_private_key_pem` | PEM private key when the module generated the key pair, otherwise null. Sensitive -- retrieve with: terraform output -raw ssh_private_key_pem. **(sensitive)** |
| `ssh_private_key_secret_id` | Key Vault secret ID holding the generated private key, or null when not stored in a vault. |
| `ssh_public_key_openssh` | The public key configured on the VM, whether supplied or generated. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
