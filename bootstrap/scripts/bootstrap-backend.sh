#!/usr/bin/env bash
# Creates the Azure Storage backend that holds Terraform state.
#
# Bash equivalent of bootstrap-backend.ps1, for Linux, macOS, WSL and build agents.
#
# This is the one thing that cannot be managed by the Terraform it stores state for,
# so it is a script you run once per subscription before any terraform init.
#
# What it creates:
#   - a resource group for shared state, with a CanNotDelete lock
#   - a ZRS storage account: versioning, 30-day soft delete, no public blob access,
#     TLS 1.2 floor, and shared key auth DISABLED (Entra ID only)
#   - one container per environment tier
#   - a Storage Blob Data Contributor grant for whoever runs this
#
# Shared key auth is off deliberately. Terraform authenticates to state with your
# Entra ID identity via use_azuread_auth = true, so there is no storage key to leak,
# store or rotate.
#
# Usage:
#   ./bootstrap-backend.sh --location westeurope
#   ./bootstrap-backend.sh --location westeurope --storage-account sttfstatepay001
#   ./bootstrap-backend.sh --location westeurope --grant <object-id> --grant <object-id>
#   ./bootstrap-backend.sh --location westeurope --dry-run

set -euo pipefail

LOCATION=""
RESOURCE_GROUP="rg-tfstate-shared"
STORAGE_ACCOUNT=""
SUBSCRIPTION_ID=""
CONTAINERS=("tfstate" "tfstate-prod")
GRANTS=()
SKIP_LOCK=0
DRY_RUN=0

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"

cyan() { printf '\033[36m==> %s\033[0m\n' "$1"; }
green() { printf '\033[32m    %s\033[0m\n' "$1"; }
yellow() { printf '\033[33m    %s\033[0m\n' "$1"; }
red() { printf '\033[31m    %s\033[0m\n' "$1"; }

usage() {
  sed -n '2,25p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'
  exit 1
}

run() {
  if [ "$DRY_RUN" = "1" ]; then
    echo "    [dry-run] $*"
  else
    "$@"
  fi
}

while [ $# -gt 0 ]; do
  case "$1" in
    --location) LOCATION="$2"; shift 2 ;;
    --resource-group) RESOURCE_GROUP="$2"; shift 2 ;;
    --storage-account) STORAGE_ACCOUNT="$2"; shift 2 ;;
    --subscription) SUBSCRIPTION_ID="$2"; shift 2 ;;
    --container) CONTAINERS+=("$2"); shift 2 ;;
    --grant) GRANTS+=("$2"); shift 2 ;;
    --skip-lock) SKIP_LOCK=1; shift ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    *) red "Unknown argument: $1"; usage ;;
  esac
done

[ -n "$LOCATION" ] || { red "--location is required"; usage; }

# --- preflight ---------------------------------------------------------------

command -v az >/dev/null 2>&1 || { red "Azure CLI (az) not found on PATH."; exit 1; }

if ! az account show >/dev/null 2>&1; then
  red "Not signed in to Azure. Run: az login"
  exit 1
fi

if [ -n "$SUBSCRIPTION_ID" ]; then
  cyan "Selecting subscription $SUBSCRIPTION_ID"
  az account set --subscription "$SUBSCRIPTION_ID"
fi

SUBSCRIPTION_ID=$(az account show --query id -o tsv)
SUBSCRIPTION_NAME=$(az account show --query name -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)
SIGNED_IN_USER=$(az account show --query user.name -o tsv)
SIGNED_IN_OID=$(az ad signed-in-user show --query id -o tsv 2>/dev/null || echo "")

cyan "Context"
green "Subscription : $SUBSCRIPTION_NAME ($SUBSCRIPTION_ID)"
green "Tenant       : $TENANT_ID"
green "Identity     : $SIGNED_IN_USER"
[ "$DRY_RUN" = "1" ] && yellow "DRY RUN: nothing will be created."

if [ -z "$STORAGE_ACCOUNT" ]; then
  # Storage account names are global, so a random suffix avoids collisions.
  SUFFIX=$(LC_ALL=C tr -dc 'a-z0-9' </dev/urandom | head -c 6)
  STORAGE_ACCOUNT="sttfstate${SUFFIX}"
  yellow "No --storage-account given; generated: $STORAGE_ACCOUNT"
fi

if ! printf '%s' "$STORAGE_ACCOUNT" | grep -Eq '^[a-z0-9]{3,24}$'; then
  red "Invalid storage account name '$STORAGE_ACCOUNT': must be 3-24 lowercase alphanumeric."
  exit 1
fi

# --- resource group ----------------------------------------------------------

cyan "Resource group $RESOURCE_GROUP"
if [ "$(az group exists --name "$RESOURCE_GROUP")" = "true" ]; then
  green "Already exists; leaving as is."
else
  run az group create \
    --name "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --tags purpose=terraform-state managedBy=bootstrap-script criticality=high \
    --output none
  green "Created."
fi

# --- storage account ---------------------------------------------------------

cyan "Storage account $STORAGE_ACCOUNT"
if az storage account show --name "$STORAGE_ACCOUNT" --resource-group "$RESOURCE_GROUP" >/dev/null 2>&1; then
  green "Already exists; leaving as is."
else
  run az storage account create \
    --name "$STORAGE_ACCOUNT" \
    --resource-group "$RESOURCE_GROUP" \
    --location "$LOCATION" \
    --sku Standard_ZRS \
    --kind StorageV2 \
    --min-tls-version TLS1_2 \
    --allow-blob-public-access false \
    --allow-shared-key-access false \
    --https-only true \
    --tags purpose=terraform-state managedBy=bootstrap-script criticality=high \
    --output none
  green "Created (ZRS, TLS 1.2 floor, no public access, shared keys disabled)."

  cyan "Enabling blob versioning and soft delete"
  run az storage account blob-service-properties update \
    --account-name "$STORAGE_ACCOUNT" \
    --resource-group "$RESOURCE_GROUP" \
    --enable-versioning true \
    --enable-delete-retention true \
    --delete-retention-days 30 \
    --enable-container-delete-retention true \
    --container-delete-retention-days 30 \
    --output none
  green "Versioning on, 30-day soft delete on blobs and containers."
fi

if [ "$DRY_RUN" = "1" ]; then
  STORAGE_ID="/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RESOURCE_GROUP/providers/Microsoft.Storage/storageAccounts/$STORAGE_ACCOUNT"
else
  STORAGE_ID=$(az storage account show --name "$STORAGE_ACCOUNT" --resource-group "$RESOURCE_GROUP" --query id -o tsv)
fi

# --- RBAC --------------------------------------------------------------------
# Grant data-plane access BEFORE creating containers: with shared keys disabled,
# container creation itself goes through Entra ID and needs this role.

cyan "Granting Storage Blob Data Contributor"
PRINCIPALS=()
[ -n "$SIGNED_IN_OID" ] && PRINCIPALS+=("$SIGNED_IN_OID")
if [ ${#GRANTS[@]} -gt 0 ]; then
  PRINCIPALS+=("${GRANTS[@]}")
fi

for PRINCIPAL in "${PRINCIPALS[@]}"; do
  EXISTING=$(az role assignment list \
    --assignee "$PRINCIPAL" \
    --role "Storage Blob Data Contributor" \
    --scope "$STORAGE_ID" \
    --query "[0].id" -o tsv 2>/dev/null || echo "")

  if [ -n "$EXISTING" ]; then
    green "$PRINCIPAL already has the role."
  else
    run az role assignment create \
      --assignee-object-id "$PRINCIPAL" \
      --assignee-principal-type ServicePrincipal \
      --role "Storage Blob Data Contributor" \
      --scope "$STORAGE_ID" \
      --output none 2>/dev/null \
      || run az role assignment create \
        --assignee "$PRINCIPAL" \
        --role "Storage Blob Data Contributor" \
        --scope "$STORAGE_ID" \
        --output none
    green "Granted to $PRINCIPAL."
  fi
done

# Role assignments are eventually consistent; the container calls below 403 if raced.
if [ "$DRY_RUN" != "1" ]; then
  yellow "Waiting 30s for RBAC propagation before touching the data plane..."
  sleep 30
fi

# --- containers --------------------------------------------------------------

for CONTAINER in "${CONTAINERS[@]}"; do
  cyan "Container $CONTAINER"
  EXISTS=$(az storage container exists \
    --name "$CONTAINER" \
    --account-name "$STORAGE_ACCOUNT" \
    --auth-mode login \
    --query exists -o tsv 2>/dev/null || echo "false")

  if [ "$EXISTS" = "true" ]; then
    green "Already exists."
  else
    run az storage container create \
      --name "$CONTAINER" \
      --account-name "$STORAGE_ACCOUNT" \
      --auth-mode login \
      --output none
    green "Created."
  fi
done

# --- lock --------------------------------------------------------------------

if [ "$SKIP_LOCK" != "1" ]; then
  cyan "Locking the state resource group"
  LOCK=$(az lock list --resource-group "$RESOURCE_GROUP" \
    --query "[?name=='tfstate-donotdelete'].id" -o tsv 2>/dev/null || echo "")
  if [ -n "$LOCK" ]; then
    green "Lock already present."
  else
    run az lock create \
      --name tfstate-donotdelete \
      --resource-group "$RESOURCE_GROUP" \
      --lock-type CanNotDelete \
      --notes "Terraform state. Deleting this is unrecoverable. Remove the lock deliberately." \
      --output none
    green "CanNotDelete lock created."
  fi
fi

# --- output ------------------------------------------------------------------

echo ""
cyan "Backend is ready. Put these values in each envs/<env>/backend.hcl:"
echo ""
echo "resource_group_name  = \"$RESOURCE_GROUP\""
echo "storage_account_name = \"$STORAGE_ACCOUNT\""
echo "container_name       = \"${CONTAINERS[0]}\""
echo "key                  = \"<workload>/<env>.tfstate\""
echo "use_azuread_auth     = true"
echo ""

# Write the values straight into the env files.
if [ "$DRY_RUN" != "1" ] && [ -d "$REPO_ROOT/envs" ]; then
  for ENV_DIR in "$REPO_ROOT"/envs/*/; do
    BACKEND_FILE="$ENV_DIR/backend.hcl"
    [ -f "$BACKEND_FILE" ] || continue
    grep -q 'REPLACE_WITH_STATE_ACCOUNT' "$BACKEND_FILE" || continue

    sed -i.bak \
      -e "s/REPLACE_WITH_STATE_ACCOUNT/$STORAGE_ACCOUNT/" \
      -e "s|resource_group_name  = \"[^\"]*\"|resource_group_name  = \"$RESOURCE_GROUP\"|" \
      "$BACKEND_FILE"
    rm -f "$BACKEND_FILE.bak"
    green "Updated $BACKEND_FILE"
  done
fi

echo ""
cyan "Then, from an env directory:"
echo "  terraform init -backend-config=backend.hcl"
echo ""
