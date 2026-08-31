# app-platform

App platform: App Service and/or Container Apps, optionally fronted by
Application Gateway with WAF.

App Service and Container Apps are enabled independently rather than as an
either/or switch, because a real estate often runs both -- a legacy web app on App
Service alongside newer services on Container Apps.

When application_gateway_enabled is true and you pass no explicit sites, the stack
derives them from whatever it created, so the common case needs no duplicated
backend configuration.

<!-- BEGIN_GENERATED_DOCS -->

## Usage

```hcl
module "app_platform" {
  source = "./stacks/app-platform"

  foundation = {}
}
```

## Modules used

- [`app-service`](../../modules/app-service)
- [`application-gateway`](../../modules/application-gateway)
- [`container-apps`](../../modules/container-apps)
- [`function-app`](../../modules/function-app)
- [`role-assignment`](../../modules/role-assignment)

## Inputs

### Required

| Name | Type | Description |
|---|---|---|
| `foundation` | `object({ resource_group_name = string...` | Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root. |

### Optional

| Name | Type | Default | Description |
|---|---|---|---|
| `app_service_app_settings` | `map(string)` | `{}` | App settings for the web app. Reference Key Vault secrets as @Microsoft.KeyVault(SecretUri=...) rather than inlining values. |
| `app_service_enabled` | `bool` | `false` | Deploy an App Service plan and Linux web app. Choose this over Container Apps when you want the simplest managed hosting for a single app. |
| `app_service_health_check_path` | `string` | `null` | Health probe path, e.g. /healthz. Unhealthy instances get pulled from rotation, so this is cheap reliability. |
| `app_service_runtime` | `object({ dotnet_version = optional(st...` | `{ dotnet_version = "8.0" }` | Runtime for the web app. Set exactly one field, e.g. { node_version = "20-lts" }. |
| `app_service_sku` | `string` | `B1` | App Service plan SKU. B1 for dev; P1v3 or above for production, which is also the floor for slots and zone balancing. |
| `app_service_staging_slot_enabled` | `bool` | `false` | Create a staging slot for swap-based deploys. Requires Standard tier or above. |
| `app_service_vnet_integration_enabled` | `bool` | `true` | Integrate the app with the apps subnet, so it can reach private endpoints and VNet resources. |
| `application_gateway_enabled` | `bool` | `false` | Deploy an Application Gateway in the appgw subnet to front your apps with WAF and TLS termination. |
| `application_gateway_sites` | `map(object({ priority = number host_n...` | `{}` | Sites published through the gateway, keyed by logical name. See the application-gateway module for the full field list. Leave empty to have the stack publish the app it created. |
| `application_gateway_waf_mode` | `string` | `Detection` | WAF mode: Detection or Prevention. Start in Detection and review the logs before enforcing. |
| `container_apps` | `map(object({ image = string cpu = opt...` | `{}` | Container apps keyed by app name. See the container-apps module for the full field list. |
| `container_apps_enabled` | `bool` | `false` | Deploy a Container Apps environment and apps. Choose this over App Service when you want scale-to-zero, revisions, or several services sharing an environment. |
| `container_apps_internal_only` | `bool` | `false` | Give the Container Apps environment an internal load balancer only, so apps are reachable from the VNet but not the internet. Front it with Application Gateway to publish. |
| `container_apps_secrets` | `map(string)` | `{}` | Secret values available to the container apps, keyed by secret name. Reference them from an app via secret_env. **(sensitive)** |
| `function_app_enabled` | `bool` | `false` | Deploy a Linux function app. Requires a storage account for the runtime, which the foundation provides. |
| `function_app_hosting_plan` | `string` | `consumption` | consumption (scales to zero, cold starts, no VNet integration), premium (pre-warmed, VNet integration, no execution cap), or dedicated (runs on an App Service plan you already pay for). |
| `function_app_runtime` | `object({ dotnet_version = optional(st...` | `{ dotnet_version = "8.0" us...` | Function runtime. Set exactly one field, e.g. { python_version = "3.12" } or { node_version = "20" }. |
| `function_app_settings` | `map(string)` | `{}` | Application settings for the function app. Reference secrets as @Microsoft.KeyVault(SecretUri=...). |
| `function_app_storage_account_name` | `string` | `null` | Runtime storage account name. Defaults to the foundation's workload storage account. |
| `function_app_storage_uses_managed_identity` | `bool` | `false` | Authenticate to the runtime storage account with managed identity rather than a key. The identity then needs Storage Blob Data Owner plus Queue and Table Data Contributor; Blob alone leaves timer triggers silently broken. |
| `function_app_vnet_integration_enabled` | `bool` | `false` | Integrate the function app with the apps subnet. Requires the premium or dedicated plan; ignored on consumption. |

## Outputs

| Name | Description |
|---|---|
| `app_service_identity_principal_id` | Principal ID of the web app identity, or null. |
| `app_service_staging_hostname` | Staging slot hostname, or null when the slot is disabled. |
| `app_service_url` | HTTPS URL of the web app, or null when App Service is disabled. |
| `application_gateway_public_ip` | Public IP of the Application Gateway, or null when disabled. Point your DNS records here. |
| `application_gateway_waf_policy_id` | WAF policy ID, or null when the gateway or WAF is disabled. |
| `container_app_fqdns` | Map of container app name to its ingress FQDN. |
| `container_app_identity_principal_ids` | Map of container app name to its identity principal ID. |
| `container_apps_environment_id` | Container Apps environment ID, or null when disabled. |
| `function_app_identity_principal_id` | Principal ID of the function app identity, or null. |
| `function_app_url` | HTTPS URL of the function app, or null when disabled. |

<!-- END_GENERATED_DOCS -->

_Generated by `scripts/gen-module-docs.py`. Edit the HCL descriptions, not this file, then re-run it._
