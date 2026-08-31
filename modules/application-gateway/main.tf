# Application Gateway v2 with optional WAF policy.
#
# Application Gateway configuration is a graph of six correlated collections
# (frontend ports, listeners, pools, settings, probes, rules) where names must match
# exactly across them. This module derives all of it from the `sites` map, so a typo
# cannot silently point a listener at the wrong pool.
#
# Naming convention used throughout, derived from each site key:
#   pool-<site>  probe-<site>  settings-<site>  listener-<site>  rule-<site>

locals {
  public_frontend_name  = "frontend-public"
  private_frontend_name = "frontend-private"

  private_frontend_enabled = var.private_frontend_ip_address != null
  waf_enabled              = var.waf_policy_enabled && var.sku_name == "WAF_v2"

  # Distinct frontend ports across all sites, plus 443 for any site that redirects
  # HTTP to HTTPS (the redirect target listener needs its own port entry).
  frontend_ports = distinct(concat(
    [for key, site in var.sites : site.frontend_port],
    [for key, site in var.sites : 443 if site.frontend_https || site.redirect_http_to_https],
  ))

  # Sites presenting a certificate from Key Vault.
  ssl_sites = {
    for key, site in var.sites : key => site
    if site.ssl_certificate_key_vault_secret_id != null
  }

  identity_enabled = length(var.identity_ids) > 0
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

resource "azurerm_web_application_firewall_policy" "this" {
  count = local.waf_enabled ? 1 : 0

  name                = "waf-${var.name}"
  resource_group_name = var.resource_group_name
  location            = var.location

  policy_settings {
    enabled                     = true
    mode                        = var.waf_mode
    file_upload_limit_in_mb     = var.waf_file_upload_limit_mb
    max_request_body_size_in_kb = var.waf_max_request_body_size_kb
    request_body_check          = true
  }

  managed_rules {
    managed_rule_set {
      type    = "OWASP"
      version = var.waf_rule_set_version
    }
  }

  tags = var.tags
}

resource "azurerm_application_gateway" "this" {
  name                = var.name
  resource_group_name = var.resource_group_name
  location            = var.location
  zones               = length(var.zones) > 0 ? var.zones : null
  enable_http2        = var.http2_enabled

  firewall_policy_id = local.waf_enabled ? azurerm_web_application_firewall_policy.this[0].id : null

  sku {
    name = var.sku_name
    tier = var.sku_name
  }

  autoscale_configuration {
    min_capacity = var.autoscale_min_capacity
    max_capacity = var.autoscale_max_capacity
  }

  gateway_ip_configuration {
    name      = "gateway-ip-configuration"
    subnet_id = var.subnet_id
  }

  frontend_ip_configuration {
    name                 = local.public_frontend_name
    public_ip_address_id = azurerm_public_ip.this.id
  }

  dynamic "frontend_ip_configuration" {
    for_each = local.private_frontend_enabled ? [1] : []

    content {
      name                          = local.private_frontend_name
      subnet_id                     = var.subnet_id
      private_ip_address            = var.private_frontend_ip_address
      private_ip_address_allocation = "Static"
    }
  }

  dynamic "frontend_port" {
    for_each = local.frontend_ports

    content {
      name = "port-${frontend_port.value}"
      port = frontend_port.value
    }
  }

  dynamic "identity" {
    for_each = local.identity_enabled ? [1] : []

    content {
      type         = "UserAssigned"
      identity_ids = var.identity_ids
    }
  }

  dynamic "ssl_certificate" {
    for_each = local.ssl_sites

    content {
      name                = "cert-${ssl_certificate.key}"
      key_vault_secret_id = ssl_certificate.value.ssl_certificate_key_vault_secret_id
    }
  }

  dynamic "backend_address_pool" {
    for_each = var.sites

    content {
      name         = "pool-${backend_address_pool.key}"
      fqdns        = length(backend_address_pool.value.backend_fqdns) > 0 ? backend_address_pool.value.backend_fqdns : null
      ip_addresses = length(backend_address_pool.value.backend_ip_addresses) > 0 ? backend_address_pool.value.backend_ip_addresses : null
    }
  }

  dynamic "probe" {
    for_each = var.sites

    content {
      name     = "probe-${probe.key}"
      protocol = probe.value.backend_protocol
      path     = probe.value.probe_path
      port     = probe.value.backend_port
      interval = 30
      timeout  = 30

      unhealthy_threshold = 3

      # Sending the backend's own hostname is what you want for App Service and any
      # multi-tenant backend that routes on Host; otherwise it returns 404s that look
      # like an unhealthy backend.
      pick_host_name_from_backend_http_settings = probe.value.pick_host_name_from_backend

      match {
        status_code = probe.value.probe_status_codes
      }
    }
  }

  dynamic "backend_http_settings" {
    for_each = var.sites

    content {
      name                  = "settings-${backend_http_settings.key}"
      port                  = backend_http_settings.value.backend_port
      protocol              = backend_http_settings.value.backend_protocol
      cookie_based_affinity = backend_http_settings.value.cookie_based_affinity
      request_timeout       = backend_http_settings.value.request_timeout
      probe_name            = "probe-${backend_http_settings.key}"

      pick_host_name_from_backend_address = backend_http_settings.value.pick_host_name_from_backend
    }
  }

  dynamic "http_listener" {
    for_each = var.sites

    content {
      name = "listener-${http_listener.key}"

      frontend_ip_configuration_name = http_listener.value.use_private_frontend && local.private_frontend_enabled ? local.private_frontend_name : local.public_frontend_name
      frontend_port_name             = "port-${http_listener.value.frontend_https ? 443 : http_listener.value.frontend_port}"
      protocol                       = http_listener.value.frontend_https ? "Https" : "Http"
      ssl_certificate_name           = http_listener.value.ssl_certificate_key_vault_secret_id != null ? "cert-${http_listener.key}" : null
      host_names                     = length(http_listener.value.host_names) > 0 ? http_listener.value.host_names : null
    }
  }

  # Extra HTTP listener for sites that redirect plain HTTP to HTTPS.
  dynamic "http_listener" {
    for_each = { for key, site in var.sites : key => site if site.redirect_http_to_https }

    content {
      name = "listener-${http_listener.key}-http"

      frontend_ip_configuration_name = http_listener.value.use_private_frontend && local.private_frontend_enabled ? local.private_frontend_name : local.public_frontend_name
      frontend_port_name             = "port-80"
      protocol                       = "Http"
      host_names                     = length(http_listener.value.host_names) > 0 ? http_listener.value.host_names : null
    }
  }

  dynamic "redirect_configuration" {
    for_each = { for key, site in var.sites : key => site if site.redirect_http_to_https }

    content {
      name                 = "redirect-${redirect_configuration.key}"
      redirect_type        = "Permanent"
      target_listener_name = "listener-${redirect_configuration.key}"
      include_path         = true
      include_query_string = true
    }
  }

  dynamic "request_routing_rule" {
    for_each = var.sites

    content {
      name                       = "rule-${request_routing_rule.key}"
      priority                   = request_routing_rule.value.priority
      rule_type                  = "Basic"
      http_listener_name         = "listener-${request_routing_rule.key}"
      backend_address_pool_name  = "pool-${request_routing_rule.key}"
      backend_http_settings_name = "settings-${request_routing_rule.key}"
    }
  }

  dynamic "request_routing_rule" {
    for_each = { for key, site in var.sites : key => site if site.redirect_http_to_https }

    content {
      name                        = "rule-${request_routing_rule.key}-redirect"
      priority                    = request_routing_rule.value.priority + 10000
      rule_type                   = "Basic"
      http_listener_name          = "listener-${request_routing_rule.key}-http"
      redirect_configuration_name = "redirect-${request_routing_rule.key}"
    }
  }

  tags = var.tags
}

resource "azurerm_monitor_diagnostic_setting" "this" {
  count = var.log_analytics_workspace_id != null ? 1 : 0

  name                       = "diag-to-law"
  target_resource_id         = azurerm_application_gateway.this.id
  log_analytics_workspace_id = var.log_analytics_workspace_id

  enabled_log {
    category = "ApplicationGatewayAccessLog"
  }

  enabled_log {
    category = "ApplicationGatewayPerformanceLog"
  }

  enabled_log {
    category = "ApplicationGatewayFirewallLog"
  }

  enabled_metric {
    category = "AllMetrics"
  }
}
