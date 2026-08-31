terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0, < 5.0"
    }
  }

  # Partial backend configuration. The remaining values come from backend.hcl:
  #   terraform init -backend-config=backend.hcl
  # Keeping them out of code means the same configuration works against any
  # subscription without edits, and the pipeline supplies them per environment.
  backend "azurerm" {}
}

provider "azurerm" {
  subscription_id = var.subscription_id

  features {
    key_vault {
      # Dev vaults should be genuinely destroyable. Prod overrides this to false so a
      # destroy cannot purge a vault that other systems still depend on.
      purge_soft_delete_on_destroy    = true
      recover_soft_deleted_key_vaults = true
    }

    resource_group {
      # Refuse to delete a resource group that still contains resources Terraform
      # does not know about. This has saved more estates than any other single flag.
      prevent_deletion_if_contains_resources = true
    }
  }
}
