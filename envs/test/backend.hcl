# Backend configuration for the test environment.
# Initialise with: terraform init -backend-config=backend.hcl

resource_group_name  = "rg-tfstate-shared"
storage_account_name = "REPLACE_WITH_STATE_ACCOUNT"
container_name       = "tfstate"
key                  = "payments/test.tfstate"
use_azuread_auth     = true
