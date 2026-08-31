output "id" {
  description = "AKS cluster resource ID."
  value       = azurerm_kubernetes_cluster.this.id
}

output "name" {
  description = "AKS cluster name."
  value       = azurerm_kubernetes_cluster.this.name
}

output "fqdn" {
  description = "Public API server FQDN, or null on a private cluster."
  value       = azurerm_kubernetes_cluster.this.fqdn
}

output "private_fqdn" {
  description = "Private API server FQDN, populated only for private clusters."
  value       = azurerm_kubernetes_cluster.this.private_fqdn
}

output "node_resource_group" {
  description = "Auto-generated resource group holding node VMs, disks and load balancers."
  value       = azurerm_kubernetes_cluster.this.node_resource_group
}

output "oidc_issuer_url" {
  description = "OIDC issuer URL. Use this as the issuer when federating a managed identity to a Kubernetes service account."
  value       = azurerm_kubernetes_cluster.this.oidc_issuer_url
}

output "identity_principal_id" {
  description = "Principal ID of the cluster control plane identity."
  value       = try(azurerm_kubernetes_cluster.this.identity[0].principal_id, null)
}

output "kubelet_identity_object_id" {
  description = "Object ID of the kubelet identity. This is the principal that pulls images, so grant it AcrPull rather than the cluster identity."
  value       = azurerm_kubernetes_cluster.this.kubelet_identity[0].object_id
}

output "kubelet_identity_client_id" {
  description = "Client ID of the kubelet identity."
  value       = azurerm_kubernetes_cluster.this.kubelet_identity[0].client_id
}

output "key_vault_secrets_provider_identity_object_id" {
  description = "Object ID of the Key Vault CSI driver identity, or null when the add-on is disabled. Grant this Key Vault Secrets User to let pods mount secrets."
  value       = try(azurerm_kubernetes_cluster.this.key_vault_secrets_provider[0].secret_identity[0].object_id, null)
}

output "kube_config_raw" {
  description = "Admin kubeconfig. Sensitive, and empty when local_account_disabled is true. Prefer az aks get-credentials with Entra ID over consuming this."
  value       = azurerm_kubernetes_cluster.this.kube_config_raw
  sensitive   = true
}

output "node_pool_names" {
  description = "Names of the additional node pools created by this module."
  value       = keys(azurerm_kubernetes_cluster_node_pool.this)
}
