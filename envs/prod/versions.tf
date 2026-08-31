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
      # Never purge a prod vault on destroy. Combined with purge protection on the
      # vault itself, this makes accidental permanent secret loss very hard.
      purge_soft_delete_on_destroy    = false
      recover_soft_deleted_key_vaults = true
    }

    resource_group {
      # Refuse to delete a resource group that still contains resources Terraform
      # does not know about. This has saved more estates than any other single flag.
      prevent_deletion_if_contains_resources = true
    }
  }
}
