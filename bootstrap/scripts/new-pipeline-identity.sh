#!/usr/bin/env bash
# Creates the Entra ID identity a CI pipeline uses to deploy.
#
# Bash equivalent of new-pipeline-identity.ps1. Supports Azure DevOps and GitHub
# Actions federation, plus a client-secret fallback.
#
# Auth modes:
#   oidc-ado     Federate an Azure DevOps service connection. No secret exists.
#   oidc-github  Federate a GitHub Actions workflow. No secret exists.
#   secret       Create a client secret. Use only where federation is unavailable.
#
# ---------------------------------------------------------------------------
# Azure DevOps: get the issuer and subject FIRST
# ---------------------------------------------------------------------------
# ADO generates them, so you cannot invent them. In ADO go to:
#   Project Settings -> Service connections -> New -> Azure Resource Manager
#   -> Workload identity federation (manual)
# The dialog shows an Issuer URL and a Subject Identifier. Pass both here, then paste
# the Client ID and Tenant ID this script prints back into that dialog.
#
# ---------------------------------------------------------------------------
# GitHub Actions: the subject is derived from repo and ref
# ---------------------------------------------------------------------------
# Pass --repo owner/name and one of --branch, --environment or --pull-request.
# Issuer is always https://token.actions.githubusercontent.com.
#
# ---------------------------------------------------------------------------
# Permissions granted
# ---------------------------------------------------------------------------
# Contributor AND "Role Based Access Control Administrator". Contributor alone is not
# enough: this Terraform creates role assignments (AKS to ACR, apps to Key Vault),
# which needs Microsoft.Authorization/roleAssignments/write.
#
# Deliberately not Owner: Owner also allows granting Owner, which turns a pipeline
# identity into a privilege escalation path.
#
# Usage:
#   ./new-pipeline-identity.sh --auth-mode oidc-ado \
#       --name sp-terraform-payments \
#       --issuer 'https://vstoken.dev.azure.com/<org-id>' \
#       --subject 'sc://contoso/payments/azure-prod'
#
#   ./new-pipeline-identity.sh --auth-mode oidc-github \
#       --name sp-terraform-payments --repo contoso/payments --environment prod
#
#   ./new-pipeline-identity.sh --auth-mode secret --name sp-terraform-payments

set -euo pipefail

AUTH_MODE="oidc-ado"
DISPLAY_NAME="sp-terraform-pipeline"
SUBSCRIPTION_ID=""
ISSUER=""
SUBJECT=""
REPO=""
BRANCH=""
GH_ENVIRONMENT=""
PULL_REQUEST=0
RG_SCOPE=""
EXISTING_CLIENT_ID=""
DRY_RUN=0

cyan() { printf '\033[36m==> %s\033[0m\n' "$1"; }
green() { printf '\033[32m    %s\033[0m\n' "$1"; }
yellow() { printf '\033[33m    %s\033[0m\n' "$1"; }
red() { printf '\033[31m    %s\033[0m\n' "$1"; }

usage() { sed -n '2,48p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'; exit 1; }

run() { if [ "$DRY_RUN" = "1" ]; then echo "    [dry-run] $*"; else "$@"; fi; }

while [ $# -gt 0 ]; do
  case "$1" in
    --auth-mode) AUTH_MODE="$2"; shift 2 ;;
    --name) DISPLAY_NAME="$2"; shift 2 ;;
    --subscription) SUBSCRIPTION_ID="$2"; shift 2 ;;
    --issuer) ISSUER="$2"; shift 2 ;;
    --subject) SUBJECT="$2"; shift 2 ;;
    --repo) REPO="$2"; shift 2 ;;
    --branch) BRANCH="$2"; shift 2 ;;
    --environment) GH_ENVIRONMENT="$2"; shift 2 ;;
    --pull-request) PULL_REQUEST=1; shift ;;
    --resource-group-scope) RG_SCOPE="$2"; shift 2 ;;
    --existing-client-id) EXISTING_CLIENT_ID="$2"; shift 2 ;;
    --dry-run) DRY_RUN=1; shift ;;
    -h|--help) usage ;;
    *) red "Unknown argument: $1"; usage ;;
  esac
done

case "$AUTH_MODE" in
  oidc-ado|oidc-github|secret) ;;
  *) red "auth-mode must be oidc-ado, oidc-github, or secret"; exit 1 ;;
esac

command -v az >/dev/null 2>&1 || { red "Azure CLI (az) not found on PATH."; exit 1; }
az account show >/dev/null 2>&1 || { red "Not signed in. Run: az login"; exit 1; }

[ -n "$SUBSCRIPTION_ID" ] && az account set --subscription "$SUBSCRIPTION_ID"
SUBSCRIPTION_ID=$(az account show --query id -o tsv)
SUBSCRIPTION_NAME=$(az account show --query name -o tsv)
TENANT_ID=$(az account show --query tenantId -o tsv)

# --- derive issuer and subject -----------------------------------------------

if [ "$AUTH_MODE" = "oidc-github" ]; then
  [ -n "$REPO" ] || { red "--repo owner/name is required for oidc-github"; exit 1; }
  ISSUER="https://token.actions.githubusercontent.com"
  if [ -n "$GH_ENVIRONMENT" ]; then
    SUBJECT="repo:${REPO}:environment:${GH_ENVIRONMENT}"
  elif [ "$PULL_REQUEST" = "1" ]; then
    SUBJECT="repo:${REPO}:pull_request"
  elif [ -n "$BRANCH" ]; then
    SUBJECT="repo:${REPO}:ref:refs/heads/${BRANCH}"
  else
    red "For oidc-github pass one of --environment, --branch, or --pull-request."
    exit 1
  fi
  green "Derived GitHub subject: $SUBJECT"
fi

if [ "$AUTH_MODE" = "oidc-ado" ] && { [ -z "$ISSUER" ] || [ -z "$SUBJECT" ]; }; then
  red "oidc-ado needs --issuer and --subject."
  echo ""
  echo "Get them from Azure DevOps:"
  echo "  Project Settings -> Service connections -> New service connection"
  echo "  -> Azure Resource Manager -> Workload identity federation (manual)"
  echo ""
  echo "The dialog shows an Issuer URL and a Subject Identifier. Pass both here, then"
  echo "paste the Client ID and Tenant ID this script prints back into that dialog."
  exit 1
fi

cyan "Context"
green "Subscription : $SUBSCRIPTION_NAME ($SUBSCRIPTION_ID)"
green "Tenant       : $TENANT_ID"
green "Auth mode    : $AUTH_MODE"
[ "$DRY_RUN" = "1" ] && yellow "DRY RUN: nothing will be created."

# --- app registration --------------------------------------------------------

CLIENT_ID="$EXISTING_CLIENT_ID"

if [ -z "$CLIENT_ID" ]; then
  cyan "App registration '$DISPLAY_NAME'"
  EXISTING=$(az ad app list --display-name "$DISPLAY_NAME" --query "[0].appId" -o tsv 2>/dev/null || echo "")
  if [ -n "$EXISTING" ]; then
    CLIENT_ID="$EXISTING"
    green "Already exists: $CLIENT_ID"
  elif [ "$DRY_RUN" = "1" ]; then
    CLIENT_ID="00000000-0000-0000-0000-000000000000"
    echo "    [dry-run] az ad app create --display-name $DISPLAY_NAME"
  else
    CLIENT_ID=$(az ad app create --display-name "$DISPLAY_NAME" --query appId -o tsv)
    green "Created: $CLIENT_ID"
  fi
fi

# --- service principal -------------------------------------------------------

cyan "Service principal"
SP_OID=$(az ad sp list --filter "appId eq '$CLIENT_ID'" --query "[0].id" -o tsv 2>/dev/null || echo "")
if [ -n "$SP_OID" ]; then
  green "Already exists: $SP_OID"
elif [ "$DRY_RUN" = "1" ]; then
  SP_OID="00000000-0000-0000-0000-000000000000"
  echo "    [dry-run] az ad sp create --id $CLIENT_ID"
else
  az ad sp create --id "$CLIENT_ID" --output none
  # Directory writes are eventually consistent; give replication a moment.
  sleep 10
  SP_OID=$(az ad sp list --filter "appId eq '$CLIENT_ID'" --query "[0].id" -o tsv)
  green "Created: $SP_OID"
fi

# --- credentials -------------------------------------------------------------

CLIENT_SECRET=""

if [ "$AUTH_MODE" = "secret" ]; then
  cyan "Client secret"
  if [ "$DRY_RUN" = "1" ]; then
    echo "    [dry-run] az ad app credential reset --id $CLIENT_ID"
    CLIENT_SECRET="<dry-run>"
  else
    CLIENT_SECRET=$(az ad app credential reset \
      --id "$CLIENT_ID" --append \
      --display-name "pipeline-$(date +%Y%m%d)" \
      --years 1 \
      --query password -o tsv)
    green "Created. Shown once below; it cannot be retrieved again."
  fi
else
  cyan "Federated credential"
  CRED_NAME=$([ "$AUTH_MODE" = "oidc-github" ] && echo "github-actions" || echo "azure-devops")

  if [ "$DRY_RUN" = "1" ]; then
    echo "    [dry-run] federated credential $CRED_NAME"
    echo "              issuer  = $ISSUER"
    echo "              subject = $SUBJECT"
  else
    APP_OID=$(az ad app show --id "$CLIENT_ID" --query id -o tsv)
    EXISTING_CRED=$(az ad app federated-credential list --id "$APP_OID" \
      --query "[?name=='$CRED_NAME'].id" -o tsv 2>/dev/null || echo "")

    if [ -n "$EXISTING_CRED" ]; then
      green "Federated credential '$CRED_NAME' already present."
    else
      TMP=$(mktemp)
      cat > "$TMP" <<JSON
{
  "name": "$CRED_NAME",
  "issuer": "$ISSUER",
  "subject": "$SUBJECT",
  "description": "Workload identity federation created by new-pipeline-identity.sh",
  "audiences": ["api://AzureADTokenExchange"]
}
JSON
      az ad app federated-credential create --id "$APP_OID" --parameters "@$TMP" --output none
      rm -f "$TMP"
      green "Created. No secret exists for this identity."
    fi
  fi
fi

# --- role assignments --------------------------------------------------------

if [ -n "$RG_SCOPE" ]; then
  SCOPE="/subscriptions/$SUBSCRIPTION_ID/resourceGroups/$RG_SCOPE"
else
  SCOPE="/subscriptions/$SUBSCRIPTION_ID"
fi

cyan "Role assignments at $SCOPE"

for ROLE in "Contributor" "Role Based Access Control Administrator"; do
  EXISTING=$(az role assignment list \
    --assignee "$CLIENT_ID" --role "$ROLE" --scope "$SCOPE" \
    --query "[0].id" -o tsv 2>/dev/null || echo "")

  if [ -n "$EXISTING" ]; then
    green "$ROLE already assigned."
  else
    run az role assignment create \
      --assignee-object-id "$SP_OID" \
      --assignee-principal-type ServicePrincipal \
      --role "$ROLE" \
      --scope "$SCOPE" \
      --output none
    green "$ROLE assigned."
  fi
done

yellow 'Key Vault data-plane access is separate: grant "Key Vault Administrator" on the'
yellow 'vault (or set key_vault_admin_principal_ids in tfvars) if the pipeline needs to'
yellow 'read or write secrets.'

# --- output ------------------------------------------------------------------

echo ""
cyan "--- Service connection / workflow values ---"
echo ""
echo "Subscription ID   : $SUBSCRIPTION_ID"
echo "Subscription name : $SUBSCRIPTION_NAME"
echo "Tenant ID         : $TENANT_ID"
echo "Client ID         : $CLIENT_ID"
echo "SP object ID      : $SP_OID"

case "$AUTH_MODE" in
  oidc-ado)
    echo ""
    green "Paste the Client ID and Tenant ID into the ADO manual federation dialog,"
    green "then verify and save the service connection."
    echo ""
    cyan "Pipeline: pipelines/azure-pipelines.yml with authMode: oidc"
    ;;
  oidc-github)
    echo ""
    green "Add these as GitHub repository secrets (or variables):"
    echo "  AZURE_CLIENT_ID       = $CLIENT_ID"
    echo "  AZURE_TENANT_ID       = $TENANT_ID"
    echo "  AZURE_SUBSCRIPTION_ID = $SUBSCRIPTION_ID"
    echo ""
    green "The workflow needs: permissions: { id-token: write, contents: read }"
    echo ""
    cyan "Workflow: .github/workflows/terraform.yml"
    ;;
  secret)
    echo ""
    yellow "Client secret     : $CLIENT_SECRET"
    echo ""
    yellow "Store it now: it cannot be retrieved again."
    yellow "Put it in Key Vault linked to a variable group rather than pasting it into a"
    yellow "pipeline variable. Set a reminder to rotate it within a year."
    echo ""
    cyan "Pipeline: pipelines/azure-pipelines.yml with authMode: spn"
    ;;
esac
echo ""
