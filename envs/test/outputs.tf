# Environment outputs.
#
# These are what the pipeline surfaces and what you read after an apply. Anything
# sensitive is marked so, and retrieved deliberately with:
#   terraform output -raw <name>

output "resource_group_name" {
  description = "Resource group holding this environment."
  value       = module.foundation.resource_group_name
}

output "location" {
  description = "Region this environment is deployed to."
  value       = module.foundation.location
}

output "key_vault_uri" {
  description = "Platform Key Vault URI."
  value       = module.foundation.key_vault_uri
}

output "log_analytics_workspace_id" {
  description = "Log Analytics workspace collecting diagnostics for the environment."
  value       = module.foundation.log_analytics_workspace_id
}

output "subnet_ids" {
  description = "Map of subnet logical key to subnet ID."
  value       = module.foundation.subnet_ids
}

output "egress_ips" {
  description = "Map of NAT gateway name to its egress public IPs. These are what a downstream partner or firewall allow-lists."
  value       = module.foundation.nat_gateway_egress_ips
}

output "grafana_endpoint" {
  description = "Managed Grafana URL, or null when disabled."
  value       = module.foundation.grafana_endpoint
}

output "bastion_dns_name" {
  description = "Bastion FQDN, or null when Bastion is disabled."
  value       = module.foundation.bastion_dns_name
}

output "aks" {
  description = "AKS platform outputs, or null when the stack is disabled. Includes the kubeconfig command and workload identity client IDs."
  value = var.aks_enabled ? {
    cluster_name                 = module.aks[0].cluster_name
    cluster_fqdn                 = module.aks[0].cluster_fqdn
    cluster_private_fqdn         = module.aks[0].cluster_private_fqdn
    node_resource_group          = module.aks[0].node_resource_group
    oidc_issuer_url              = module.aks[0].oidc_issuer_url
    registry_login_server        = module.aks[0].registry_login_server
    workload_identity_client_ids = module.aks[0].workload_identity_client_ids
    kubeconfig_command           = module.aks[0].kubeconfig_command
  } : null
}

output "ai" {
  description = "AI platform outputs, or null when the stack is disabled."
  value = var.ai_enabled ? {
    ai_services_endpoint   = module.ai[0].ai_services_endpoint
    model_deployment_names = module.ai[0].model_deployment_names
    search_endpoint        = module.ai[0].search_endpoint
    foundry_hub_name       = module.ai[0].foundry_hub_name
    foundry_project_ids    = module.ai[0].foundry_project_ids
  } : null
}

output "apps" {
  description = "App platform outputs, or null when the stack is disabled."
  value = var.apps_enabled ? {
    app_service_url               = module.apps[0].app_service_url
    app_service_staging_hostname  = module.apps[0].app_service_staging_hostname
    container_app_fqdns           = module.apps[0].container_app_fqdns
    application_gateway_public_ip = module.apps[0].application_gateway_public_ip
    function_app_url              = module.apps[0].function_app_url
  } : null
}

output "data" {
  description = "Data platform outputs, or null when the stack is disabled. Passwords are in Key Vault, not here."
  value = var.data_enabled ? {
    postgresql_fqdn                = module.data[0].postgresql_fqdn
    postgresql_administrator_login = module.data[0].postgresql_administrator_login
    postgresql_password_secret_id  = module.data[0].postgresql_password_secret_id
    postgresql_database_names      = module.data[0].postgresql_database_names
    cosmosdb_endpoint              = module.data[0].cosmosdb_endpoint
    eventhub_namespace_fqdn        = module.data[0].eventhub_namespace_fqdn
    service_bus_endpoint           = module.data[0].service_bus_endpoint
    redis_hostname                 = module.data[0].redis_hostname
  } : null
}

output "vms" {
  description = "VM workload outputs, or null when the stack is disabled. Credentials are Key Vault secret IDs, not values."
  value = var.vms_enabled ? {
    linux_vm_private_ips           = module.vms[0].linux_vm_private_ips
    linux_vm_ssh_key_secret_ids    = module.vms[0].linux_vm_ssh_key_secret_ids
    windows_vm_private_ips         = module.vms[0].windows_vm_private_ips
    windows_vm_password_secret_ids = module.vms[0].windows_vm_password_secret_ids
    scale_set_ids                  = module.vms[0].scale_set_ids
  } : null
}
