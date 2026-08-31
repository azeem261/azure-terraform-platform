# function-app

Linux function app with its plan.

`hosting_plan` is the only knob most callers need: it picks the plan SKU and then
gates the features that SKU actually supports, so you cannot accidentally ask for
VNet integration on a consumption plan and discover it at apply time.

The storage account is not optional. The Functions runtime keeps trigger state,
timer schedules and durable-function history there, and the app will not start
without it. Prefer storage_uses_managed_identity over a key, but note the identity
needs Blob Data Owner *plus* Queue and Table Data Contributor -- Blob alone leaves
timer triggers silently broken.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "example" {
  source = "./modules/function-app"

  location = "..."
  name = "..."
  resource_group_name = "..."
  storage_account_name = "..."
}
```

## Resources

- `azurerm_linux_function_app`
- `azurerm_monitor_diagnostic_setting`
- `azurerm_service_plan`

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `location` | `string` | Azure region. |
| `name` | `string` | Function app name. Forms part of the default hostname, so it must be globally unique. |
| `resource_group_name` | `string` | Resource group to create the app in. |
| `storage_account_name` | `string` | Storage account the runtime uses for triggers, timers and state. Functions cannot run without one. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `always_on` | `bool` | `false` | Keep the app warm. Must be false on the consumption plan, which Azure rejects it on. |
| `app_settings` | `map(string)` | `{}` | Application settings. Reference secrets as @Microsoft.KeyVault(SecretUri=...) rather than inlining values. |
| `application_insights_connection_string` | `string` | `null` | App Insights connection string. Functions are close to unobservable without this, so it is worth wiring up. **(sensitive)** |
| `functions_extension_version` | `string` | `~4` | Functions host version. Stay on ~4. |
| `hosting_plan` | `string` | `consumption` | Hosting model, which is the decision that shapes everything else: |
| `https_only` | `bool` | `true` | Redirect all HTTP traffic to HTTPS. |
| `identity_ids` | `list(string)` | `[]` | User-assigned identity IDs, required when identity_type includes UserAssigned. |
| `identity_type` | `string` | `SystemAssigned` | Managed identity type: SystemAssigned, UserAssigned, SystemAssigned+UserAssigned, or None. |
| `ip_restrictions` | `map(object({ priority = number action...` | `{}` | Inbound allow rules keyed by rule name. Set one of ip_address (CIDR), service_tag, or virtual_network_subnet_id. Adding any rule makes everything else implicitly denied. |
| `log_analytics_workspace_id` | `string` | `null` | Workspace to stream app logs to. Leave null to skip diagnostic settings. |
| `maximum_elastic_worker_count` | `number` | `null` | Scale-out ceiling for elastic plans. |
| `minimum_tls_version` | `string` | `1.2` | Minimum TLS version accepted. |
| `pre_warmed_instance_count` | `number` | `1` | Instances kept warm on the premium plan, which is how you avoid cold starts. Ignored elsewhere. |
| `public_network_access_enabled` | `bool` | `true` | Allow public access to the app. |
| `runtime` | `object({ dotnet_version = optional(st...` | `{ dotnet_version = "8.0" us...` | Function runtime. Set exactly one field, e.g. { python_version = "3.12" }, { node_version = "20" }, or { dotnet_version = "8.0", use_dotnet_isolated_runtime = true }. |
| `service_plan_id` | `string` | `null` | Existing plan to run on. When set, this module creates no plan. Use this to host several function apps on one plan. |
| `service_plan_name` | `string` | `null` | Name for the plan this module creates. Defaults to asp- prefixed with the app name. |
| `sku_name` | `string` | `null` | Explicit plan SKU, overriding the one implied by hosting_plan. Y1 for consumption, EP1-EP3 for premium, B1/S1/P1v3 for dedicated. |
| `storage_account_access_key` | `string` | `null` | Access key for the runtime storage account. Leave null to use managed identity instead, which requires storage_uses_managed_identity. **(sensitive)** |
| `storage_uses_managed_identity` | `bool` | `false` | Authenticate to the runtime storage account with the app's managed identity rather than a key. The identity needs Storage Blob Data Owner, Storage Queue Data Contributor and Storage Table Data Contributor on that account. |
| `tags` | `map(string)` | `{}` | Tags applied to all resources in this module. |
| `vnet_integration_subnet_id` | `string` | `null` | Subnet for regional VNet integration. Requires the premium or dedicated plan, and the subnet must be delegated to Microsoft.Web/serverFarms. Ignored on consumption, which does not support it. |

## Outputs

| Name | Description |
|---|---|
| `default_hostname` | Default hostname, without a scheme. |
| `id` | Function app resource ID. |
| `identity_principal_id` | Principal ID of the app identity, or null. Grant this access to storage, Key Vault and any triggers it reads. |
| `name` | Function app name. |
| `outbound_ip_addresses` | Comma-separated outbound IPs. Use these when allow-listing the app downstream. |
| `service_plan_id` | Plan the app runs on, whether created here or supplied. |
| `storage_role_assignments_needed` | Roles the app identity needs on the runtime storage account when storage_uses_managed_identity is true. Blob alone is not enough: without Queue and Table, timer and durable triggers fail silently. |
| `url` | Full HTTPS URL of the app. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
