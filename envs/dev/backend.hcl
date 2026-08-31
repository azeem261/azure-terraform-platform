# Backend configuration for the dev environment.
# Create these resources first with: ./bootstrap/scripts/bootstrap-backend.ps1
#
# Then initialise with:
#   terraform init -backend-config=backend.hcl
#
# use_azuread_auth means Terraform authenticates to the state blob with your Entra ID
# identity rather than a storage account key, so no key needs to exist or be rotated.

resource_group_name  = "rg-tfstate-shared"
storage_account_name = "REPLACE_WITH_STATE_ACCOUNT"
container_name       = "tfstate"
key                  = "payments/dev.tfstate"
use_azuread_auth     = true
