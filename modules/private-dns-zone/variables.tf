variable "resource_group_name" {
  description = "Resource group to create the zones in. In a hub-and-spoke topology this is normally a shared hub resource group."
  type        = string
}

variable "tags" {
  description = "Tags applied to all zones and links."
  type        = map(string)
  default     = {}
}

variable "zones" {
  description = <<-DESC
    Private DNS zones to create, by fully-qualified zone name, e.g.
    ["privatelink.blob.core.windows.net", "privatelink.vaultcore.azure.net"].

    Use the `well_known_zones` output as the lookup so you never hand-type these --
    zone names must match Azure's exactly or private endpoint resolution silently
    fails. See docs/private-endpoints.md for the service-to-zone mapping.
  DESC
  type        = list(string)
  default     = []
}

variable "virtual_network_links" {
  description = "VNets to link every zone to, keyed by a logical name. registration_enabled should stay false for privatelink zones -- it is only for auto-registering VM records."
  type = map(object({
    virtual_network_id   = string
    registration_enabled = optional(bool, false)
  }))
  default = {}
}
