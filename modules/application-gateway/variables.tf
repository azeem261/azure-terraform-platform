variable "name" {
  description = "Application Gateway name."
  type        = string
}

variable "resource_group_name" {
  description = "Resource group to create the gateway in."
  type        = string
}

variable "location" {
  description = "Azure region."
  type        = string
}

variable "tags" {
  description = "Tags applied to all resources in this module."
  type        = map(string)
  default     = {}
}

variable "subnet_id" {
  description = "Dedicated subnet for the gateway. It must contain nothing else, and needs at least a /24 to leave room for scaling."
  type        = string
}

variable "sku_name" {
  description = "SKU: Standard_v2 or WAF_v2. WAF_v2 is required to attach a firewall policy."
  type        = string
  default     = "WAF_v2"

  validation {
    condition     = contains(["Standard_v2", "WAF_v2"], var.sku_name)
    error_message = "sku_name must be Standard_v2 or WAF_v2. The v1 SKUs are retired."
  }
}

variable "zones" {
  description = "Availability zones for the gateway, e.g. [\"1\", \"2\", \"3\"]."
  type        = list(string)
  default     = ["1", "2", "3"]
}

variable "autoscale_min_capacity" {
  description = "Minimum capacity units. Each unit is roughly 10 Mbps of throughput."
  type        = number
  default     = 2
}

variable "autoscale_max_capacity" {
  description = "Maximum capacity units, up to 125."
  type        = number
  default     = 10
}

variable "http2_enabled" {
  description = "Enable HTTP/2 on the frontend."
  type        = bool
  default     = true
}

variable "private_frontend_ip_address" {
  description = "Static private IP inside the gateway subnet for an internal frontend. Leave null for a public-only gateway."
  type        = string
  default     = null
}

variable "sites" {
  description = <<-DESC
    One entry per published application. Each site expands into a backend pool, a
    health probe, backend HTTP settings, a listener and a routing rule, all wired
    together -- which is the part of Application Gateway configuration that is
    tedious and easy to get subtly wrong by hand.

    priority must be unique across sites (1-20000); lower numbers are evaluated first.

    For HTTPS, set ssl_certificate_key_vault_secret_id to the versionless secret ID of
    a certificate in Key Vault. The gateway needs a user-assigned identity with Key
    Vault Secrets User on that vault, passed via identity_ids.
  DESC
  type = map(object({
    priority = number

    host_names           = optional(list(string), [])
    frontend_port        = optional(number, 80)
    frontend_https       = optional(bool, false)
    use_private_frontend = optional(bool, false)

    backend_fqdns        = optional(list(string), [])
    backend_ip_addresses = optional(list(string), [])
    backend_port         = optional(number, 80)
    backend_protocol     = optional(string, "Http")

    probe_path                  = optional(string, "/")
    probe_status_codes          = optional(list(string), ["200-399"])
    pick_host_name_from_backend = optional(bool, true)

    cookie_based_affinity = optional(string, "Disabled")
    request_timeout       = optional(number, 30)

    ssl_certificate_key_vault_secret_id = optional(string)
    redirect_http_to_https              = optional(bool, false)
  }))
  default = {}

  validation {
    condition = alltrue([
      for key, site in var.sites :
      length(site.backend_fqdns) > 0 || length(site.backend_ip_addresses) > 0
    ])
    error_message = "Each site must specify at least one of backend_fqdns or backend_ip_addresses."
  }

  validation {
    condition     = length(distinct([for key, site in var.sites : site.priority])) == length(var.sites)
    error_message = "Every site must have a unique priority."
  }
}

variable "identity_ids" {
  description = "User-assigned identity IDs for the gateway. Required to read TLS certificates from Key Vault."
  type        = list(string)
  default     = []
}

variable "waf_policy_enabled" {
  description = "Create and attach a WAF policy. Requires sku_name WAF_v2."
  type        = bool
  default     = true
}

variable "waf_mode" {
  description = "WAF enforcement mode: Detection or Prevention. Start in Detection, review the logs, then switch to Prevention -- going straight to Prevention reliably blocks legitimate traffic."
  type        = string
  default     = "Detection"

  validation {
    condition     = contains(["Detection", "Prevention"], var.waf_mode)
    error_message = "waf_mode must be Detection or Prevention."
  }
}

variable "waf_rule_set_version" {
  description = "OWASP core rule set version, e.g. 3.2."
  type        = string
  default     = "3.2"
}

variable "waf_file_upload_limit_mb" {
  description = "Maximum request file upload size the WAF permits, in MB."
  type        = number
  default     = 100
}

variable "waf_max_request_body_size_kb" {
  description = "Maximum request body size the WAF inspects, in KB."
  type        = number
  default     = 128
}

variable "log_analytics_workspace_id" {
  description = "Workspace to stream access, performance and firewall logs to. Leave null to skip diagnostic settings."
  type        = string
  default     = null
}
