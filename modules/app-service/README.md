# app-service

Linux App Service plan and web app.

The runtime object is deliberately a single variable with one field per stack, so a
stack file says { node_version = "20-lts" } instead of nesting an
application_stack block. Setting more than one field is a configuration error the
Azure API will reject.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/app-service"

  location = "..."
  name = "..."
  resource_group_name = "..."
}
```

## Resources

- `azurerm_linux_web_app`
- `azurerm_linux_web_app_slot`
- `azurerm_monitor_diagnostic_setting`
- `azurerm_service_plan`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Azure region. |
| `name` | `string` | Web app name. Forms part of the default hostname, so it must be globally unique. |
| `resource_group_name` | `string` | Resource group to create the plan and app in. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `always_on` | `bool` | `true` | Keep the app warm. Not supported on Free or Basic B1 shared-compute tiers, where it must be false. |
| `app_settings` | `map(string)` | `{}` | Application settings. Reference secrets as @Microsoft.KeyVault(SecretUri=...) rather than pasting values here. |
| `application_insights_connection_string` | `string` | `null` | App Insights connection string. When set, the module wires up the standard telemetry app settings for you. **(sensitive)** |
| `connection_strings` | `map(object({ type = string value = st...` | `{}` | Connection strings keyed by name. type is one of SQLAzure, SQLServer, PostgreSQL, MySQL, Custom, and others. **(sensitive)** |
| `health_check_path` | `string` | `null` | Path Azure polls for instance health, e.g. /healthz. Unhealthy instances are removed from rotation, so this is the cheapest reliability win available. |
| `https_only` | `bool` | `true` | Redirect all HTTP traffic to HTTPS. |
| `identity_ids` | `list(string)` | `[]` | User-assigned identity IDs, required when identity_type includes UserAssigned. |
| `identity_type` | `string` | `SystemAssigned` | Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None. |
| `ip_restrictions` | `map(object({ priority = number action...` | `{}` | Inbound allow rules, keyed by rule name. Set one of ip_address (CIDR), service_tag, or virtual_network_subnet_id. Adding any rule makes everything else implicitly denied. |
| `log_analytics_workspace_id` | `string` | `null` | Workspace to stream app logs to. Leave null to skip diagnostic settings. |
| `minimum_tls_version` | `string` | `1.2` | Minimum TLS version accepted. |
| `public_network_access_enabled` | `bool` | `true` | Allow public access to the app. Set false when fronting the app with a private endpoint or Application Gateway. |
| `runtime` | `object({ dotnet_version = optional(st...` | `{ dotnet_version = "8.0" }` | Application runtime as a single object. Set exactly one of the fields, e.g. { dotnet_version = "8.0" }, { node_version = "20-lts" }, { python_version = "3.12" }, or { docker_image_name = "myapp:1.0", docker_registry_url = "https://crx.azurecr.io" }. |
| `service_plan_id` | `string` | `null` | Existing plan to deploy into. When set, this module creates no plan of its own, which is how you host several apps on one plan. |
| `service_plan_name` | `string` | `null` | App Service plan name. Defaults to asp- prefixed with the app name. |
| `sku_name` | `string` | `B1` | Plan SKU. B1 for dev, P1v3 or above for production. Slots, VNet integration and zone redundancy need Standard or Premium. |
| `staging_slot_enabled` | `bool` | `false` | Create a staging deployment slot for swap-based releases. Requires Standard tier or above. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |
| `vnet_integration_subnet_id` | `string` | `null` | Subnet for regional VNet integration. The subnet needs a delegation to Microsoft.Web/serverFarms and must be empty of other resources. |
| `worker_count` | `number` | `1` | Number of plan instances. |
| `zone_balancing_enabled` | `bool` | `false` | Spread instances across availability zones. Premium v2/v3 only, and worker_count must be at least 2 (and a multiple of the zone count). |

## Outputs

| Name | Description |
|---|---|
| `default_hostname` | Default hostname of the app, without a scheme. |
| `id` | Web app resource ID. |
| `identity_principal_id` | Principal ID of the app system-assigned identity, or null when it has none. Grant this access to Key Vault and databases. |
| `name` | Web app name. |
| `outbound_ip_addresses` | Comma-separated list of possible outbound IPs. Use these when allow-listing the app on a downstream firewall. |
| `service_plan_id` | Plan the app runs on, whether created here or supplied. |
| `staging_slot_hostname` | Default hostname of the staging slot, or null when the slot is disabled. |
| `staging_slot_identity_principal_id` | Principal ID of the staging slot identity, or null. Slots have their own identity, so it needs its own role assignments. |
| `url` | Full HTTPS URL of the app. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
