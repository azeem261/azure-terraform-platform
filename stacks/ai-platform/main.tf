# AI platform: AI Services with model deployments, AI Search, and an optional
# AI Foundry hub with projects.
#
# Two layers here, and they serve different audiences:
#
#   ai_services_enabled  - the runtime. An AI Services (or Azure OpenAI) account plus
#                          model deployments. This is what application code calls.
#                          Enable this alone if you are just consuming models.
#
#   foundry_hub_enabled  - the workbench. An AI Foundry hub and projects for prompt
#                          flow, evaluation and fine-tuning. Needs a Key Vault and
#                          storage account, and takes noticeably longer to provision.
#
# The cross-service grants at the bottom are what make retrieval-augmented generation
# work without API keys: the AI Services identity can query the search index, and the
# search identity can call embedding models to vectorise documents.

locals {
  ai_services_created = var.ai_services_enabled
  search_created      = var.search_enabled

  ai_services_id  = local.ai_services_created ? module.ai_services[0].id : null
  search_id       = local.search_created ? module.search[0].id : null
  ai_services_pid = local.ai_services_created ? module.ai_services[0].identity_principal_id : null
  search_pid      = local.search_created ? module.search[0].identity_principal_id : null

  # Roles for people building AI features.
  developer_grants = merge([
    for index, principal_id in var.ai_developer_principal_ids : merge(
      local.ai_services_created ? {
        "dev-${index}-openai" = {
          scope                = local.ai_services_id
          principal_id         = principal_id
          role_definition_name = "Cognitive Services OpenAI Contributor"
        }
      } : {},
      local.search_created ? {
        "dev-${index}-search" = {
          scope                = local.search_id
          principal_id         = principal_id
          role_definition_name = "Search Index Data Contributor"
        }
        "dev-${index}-search-svc" = {
          scope                = local.search_id
          principal_id         = principal_id
          role_definition_name = "Search Service Contributor"
        }
      } : {},
    )
  ]...)

  # Roles an application needs at runtime: call models, read the index.
  application_grants = merge([
    for index, principal_id in var.application_principal_ids : merge(
      local.ai_services_created ? {
        "app-${index}-openai" = {
          scope                = local.ai_services_id
          principal_id         = principal_id
          role_definition_name = "Cognitive Services OpenAI User"
          principal_type       = "ServicePrincipal"
        }
      } : {},
      local.search_created ? {
        "app-${index}-search" = {
          scope                = local.search_id
          principal_id         = principal_id
          role_definition_name = "Search Index Data Reader"
          principal_type       = "ServicePrincipal"
        }
      } : {},
    )
  ]...)

  # Service-to-service grants for keyless "on your data" retrieval.
  cross_service_grants = var.grant_ai_services_search_access && local.ai_services_created && local.search_created ? {
    ai_services_reads_search = {
      scope                = local.search_id
      principal_id         = local.ai_services_pid
      role_definition_name = "Search Index Data Reader"
      principal_type       = "ServicePrincipal"
    }
    ai_services_queries_search = {
      scope                = local.search_id
      principal_id         = local.ai_services_pid
      role_definition_name = "Search Service Contributor"
      principal_type       = "ServicePrincipal"
    }
    search_calls_models = {
      scope                = local.ai_services_id
      principal_id         = local.search_pid
      role_definition_name = "Cognitive Services OpenAI User"
      principal_type       = "ServicePrincipal"
    }
  } : {}

  # Let the search indexer read source documents from the workload storage account.
  search_storage_grants = local.search_created && var.foundation.storage_account_id != null ? {
    search_reads_storage = {
      scope                = var.foundation.storage_account_id
      principal_id         = local.search_pid
      role_definition_name = "Storage Blob Data Reader"
      principal_type       = "ServicePrincipal"
    }
  } : {}
}

module "ai_services" {
  source = "../../modules/ai-services"
  count  = var.ai_services_enabled ? 1 : 0

  name                = var.foundation.names["ai_services"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  kind                         = var.ai_services_kind
  local_authentication_enabled = var.ai_services_local_auth_enabled

  network_acls_default_action = length(var.ai_services_allowed_ip_rules) > 0 ? "Deny" : "Allow"
  allowed_ip_rules            = var.ai_services_allowed_ip_rules

  deployments = var.model_deployments

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "search" {
  source = "../../modules/ai-search"
  count  = var.search_enabled ? 1 : 0

  name                = var.foundation.names["search_service"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  sku                 = var.search_sku
  semantic_search_sku = var.search_semantic_sku
  replica_count       = var.search_replica_count
  partition_count     = var.search_partition_count

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}

module "foundry" {
  source = "../../modules/ai-foundry"
  count  = var.foundry_hub_enabled ? 1 : 0

  name                = var.foundation.names["ai_foundry"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  key_vault_id            = var.foundation.key_vault_id
  storage_account_id      = var.foundation.storage_account_id
  container_registry_id   = var.foundry_container_registry_id
  application_insights_id = var.foundation.application_insights_id

  managed_network_isolation_mode = var.foundry_managed_network_isolation_mode

  projects = var.foundry_projects

  hub_role_assignments = {
    for index, principal_id in var.ai_developer_principal_ids :
    "developer-${index}" => {
      role_definition_name = "Azure AI Developer"
      principal_id         = principal_id
    }
  }
}

module "grants" {
  source = "../../modules/role-assignment"

  assignments = merge(
    local.developer_grants,
    local.application_grants,
    local.cross_service_grants,
    local.search_storage_grants,
  )
}
