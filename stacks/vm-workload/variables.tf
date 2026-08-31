variable "foundation" {
  description = "Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root."
  type = object({
    resource_group_name        = string
    location                   = string
    tags                       = map(string)
    names                      = map(string)
    subnet_ids                 = map(string)
    log_analytics_workspace_id = optional(string)
    key_vault_id               = optional(string)
  })
}

variable "subnet_key" {
  description = "Key in foundation.subnet_ids to place VMs in."
  type        = string
  default     = "workloads"
}

variable "linux_vms" {
  description = <<-DESC
    Linux VMs keyed by VM name (the key becomes the hostname).

    Leave admin_ssh_public_key null and the module generates a key pair, storing the
    private key in the platform Key Vault and exposing it as a sensitive output. That
    is fine for dev; for anything longer-lived, supply your own public key.

    public_ip_enabled defaults to false. Reach these through Bastion -- enable it in
    the foundation with bastion_enabled = true.
  DESC
  type = map(object({
    size                 = optional(string, "Standard_B2s")
    zone                 = optional(string)
    admin_username       = optional(string, "azureuser")
    admin_ssh_public_key = optional(string)

    os_disk_storage_account_type = optional(string, "StandardSSD_LRS")
    os_disk_size_gb              = optional(number)

    source_image_reference = optional(object({
      publisher = string
      offer     = string
      sku       = string
      version   = optional(string, "latest")
      }), {
      publisher = "Canonical"
      offer     = "ubuntu-24_04-lts"
      sku       = "server"
      version   = "latest"
    })

    data_disks = optional(map(object({
      size_gb              = number
      lun                  = number
      storage_account_type = optional(string, "StandardSSD_LRS")
      caching              = optional(string, "ReadWrite")
    })), {})

    public_ip_enabled     = optional(bool, false)
    private_ip_address    = optional(string)
    custom_data           = optional(string)
    monitor_agent_enabled = optional(bool, false)
    patch_mode            = optional(string, "ImageDefault")
  }))
  default = {}
}

variable "windows_vms" {
  description = "Windows VMs keyed by VM name. Names are capped at 15 characters by Windows. Leave admin_password null to generate one into the platform Key Vault."
  type = map(object({
    size           = optional(string, "Standard_D2s_v5")
    zone           = optional(string)
    admin_username = optional(string, "azureadmin")
    admin_password = optional(string)

    os_disk_storage_account_type = optional(string, "StandardSSD_LRS")
    os_disk_size_gb              = optional(number, 128)

    source_image_reference = optional(object({
      publisher = string
      offer     = string
      sku       = string
      version   = optional(string, "latest")
      }), {
      publisher = "MicrosoftWindowsServer"
      offer     = "WindowsServer"
      sku       = "2022-datacenter-azure-edition"
      version   = "latest"
    })

    data_disks = optional(map(object({
      size_gb              = number
      lun                  = number
      storage_account_type = optional(string, "StandardSSD_LRS")
      caching              = optional(string, "ReadWrite")
    })), {})

    public_ip_enabled     = optional(bool, false)
    private_ip_address    = optional(string)
    timezone              = optional(string, "UTC")
    monitor_agent_enabled = optional(bool, false)
  }))
  default = {}
}

variable "scale_sets" {
  description = "Linux VM scale sets keyed by name. admin_ssh_public_key is required: a scale set is not a scratch box, so this module does not generate keys for it."
  type = map(object({
    sku       = optional(string, "Standard_B2s")
    instances = optional(number, 2)
    zones     = optional(list(string), ["1", "2", "3"])

    admin_username       = optional(string, "azureuser")
    admin_ssh_public_key = string

    custom_data  = optional(string)
    upgrade_mode = optional(string, "Manual")

    autoscale_enabled           = optional(bool, false)
    autoscale_min_instances     = optional(number, 2)
    autoscale_max_instances     = optional(number, 6)
    autoscale_out_cpu_threshold = optional(number, 75)
    autoscale_in_cpu_threshold  = optional(number, 25)
  }))
  default = {}
}

variable "vm_role_assignments" {
  description = "Roles granted to every VM identity created by this stack, keyed by logical name, e.g. { kv = { scope = \"<vault-id>\", role_definition_name = \"Key Vault Secrets User\" } }."
  type = map(object({
    scope                = string
    role_definition_name = string
  }))
  default = {}
}
