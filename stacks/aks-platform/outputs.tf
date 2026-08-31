output "cluster_id" {
  description = "AKS cluster resource ID."
  value       = module.aks.id
}

output "cluster_name" {
  description = "AKS cluster name. Use with: az aks get-credentials -g <rg> -n <name>."
  value       = module.aks.name
}

output "cluster_fqdn" {
  description = "API server FQDN. Private clusters return null here; see cluster_private_fqdn."
  value       = module.aks.fqdn
}

output "cluster_private_fqdn" {
  description = "Private API server FQDN, populated only for private clusters."
  value       = module.aks.private_fqdn
}

output "node_resource_group" {
  description = "Auto-generated resource group holding node VMs, disks and load balancers."
  value       = module.aks.node_resource_group
}

output "oidc_issuer_url" {
  description = "Cluster OIDC issuer URL, used as the issuer for federated credentials."
  value       = module.aks.oidc_issuer_url
}

output "kubelet_identity_object_id" {
  description = "Kubelet identity object ID. This is the principal that pulls images."
  value       = module.aks.kubelet_identity_object_id
}

output "registry_login_server" {
  description = "Registry login server, or null when no registry was created. Use as the image prefix."
  value       = try(module.registry[0].login_server, null)
}

output "registry_id" {
  description = "Registry resource ID, or null when none was created."
  value       = try(module.registry[0].id, null)
}

output "workload_identity_client_ids" {
  description = "Map of workload identity key to client ID. Put these in the azure.workload.identity/client-id annotation on the matching Kubernetes service account."
  value       = { for key, identity in module.workload_identity : key => identity.client_id }
}

output "workload_identity_principal_ids" {
  description = "Map of workload identity key to principal (object) ID, for any further role assignments."
  value       = { for key, identity in module.workload_identity : key => identity.principal_id }
}

output "kubeconfig_command" {
  description = "Ready-to-run command to fetch cluster credentials."
  value       = "az aks get-credentials --resource-group ${var.foundation.resource_group_name} --name ${module.aks.name} --overwrite-existing"
}
