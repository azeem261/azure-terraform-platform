# Backend configuration for the production environment.
# Initialise with: terraform init -backend-config=backend.hcl
#
# Keep prod state in its own container (and ideally its own storage account and
# subscription) so a mistake in a lower environment cannot reach it.

resource_group_name  = "rg-tfstate-shared"
storage_account_name = "REPLACE_WITH_STATE_ACCOUNT"
container_name       = "tfstate-prod"
key                  = "payments/prod.tfstate"
use_azuread_auth     = true
