#!/usr/bin/env bash
# Bash equivalent of scripts/tf.ps1, for Linux build agents and WSL.
#
# Usage:
#   ./scripts/tf.sh <env> <action> [extra terraform args...]
#
# Examples:
#   ./scripts/tf.sh dev init
#   ./scripts/tf.sh dev plan
#   ./scripts/tf.sh prod apply
#
# Environment variables:
#   AUTO_APPROVE=1     skip the interactive confirmation
#   I_REALLY_MEAN_IT=1 permit destroy against prod

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

ENVIRONMENT="${1:-}"
ACTION="${2:-}"
shift 2 2>/dev/null || true
EXTRA_ARGS=("$@")

cyan() { printf '\033[36m==> %s\033[0m\n' "$1"; }
green() { printf '\033[32m    %s\033[0m\n' "$1"; }
yellow() { printf '\033[33m    %s\033[0m\n' "$1"; }
red() { printf '\033[31m    %s\033[0m\n' "$1"; }

usage() {
  cat <<'USAGE'
Usage: ./scripts/tf.sh <env> <action> [extra args]

  env     any directory under envs/ (dev, qa, staging, uat, prod, ...)
  action  init | plan | apply | destroy | output | fmt | validate | show | refresh | console
USAGE
  exit 1
}

[ -n "$ENVIRONMENT" ] && [ -n "$ACTION" ] || usage

# Environments are discovered from envs/, so one created with new-environment.sh
# works here with no edit.
if [ ! -d "$REPO_ROOT/envs/$ENVIRONMENT" ]; then
  red "No such environment: $ENVIRONMENT"
  AVAILABLE=$(find "$REPO_ROOT/envs" -mindepth 1 -maxdepth 1 -type d -exec basename {} \; 2>/dev/null | sort | tr '
' ' ')
  red "Available: $AVAILABLE"
  red ""
  red "Create one with: ./scripts/new-environment.sh --name $ENVIRONMENT --address-space <cidr>"
  exit 1
fi

ENV_DIR="$REPO_ROOT/envs/$ENVIRONMENT"
BACKEND_FILE="$ENV_DIR/backend.hcl"
VAR_FILE="$ENV_DIR/terraform.tfvars"

[ -d "$ENV_DIR" ] || { red "No such environment directory: $ENV_DIR"; exit 1; }
command -v terraform >/dev/null 2>&1 || { red "terraform not found on PATH"; exit 1; }

if [ -f "$BACKEND_FILE" ] && grep -q 'REPLACE_WITH_STATE_ACCOUNT' "$BACKEND_FILE"; then
  red "$BACKEND_FILE still has the REPLACE_WITH_STATE_ACCOUNT placeholder."
  red "Run bootstrap/scripts/bootstrap-backend.ps1 first."
  exit 1
fi

# --- subscription guard ------------------------------------------------------

EXPECTED_SUB=""
if [ -f "$VAR_FILE" ]; then
  EXPECTED_SUB=$(grep -E '^\s*subscription_id\s*=' "$VAR_FILE" | head -1 | sed -E 's/.*"([^"]+)".*/\1/') || true
fi

if command -v az >/dev/null 2>&1; then
  if CURRENT_SUB=$(az account show --query id -o tsv 2>/dev/null); then
    CURRENT_NAME=$(az account show --query name -o tsv 2>/dev/null || echo "unknown")
    cyan "Context"
    green "Environment  : $ENVIRONMENT"
    green "Subscription : $CURRENT_NAME ($CURRENT_SUB)"

    if [ -n "$EXPECTED_SUB" ] && [ "$EXPECTED_SUB" != "00000000-0000-0000-0000-000000000000" ]; then
      if [ "$CURRENT_SUB" != "$EXPECTED_SUB" ]; then
        red "MISMATCH: tfvars targets $EXPECTED_SUB but you are signed in to $CURRENT_SUB"
        red "Switch with: az account set --subscription $EXPECTED_SUB"
        exit 1
      fi
      green "Subscription matches tfvars."
    fi
  else
    yellow "Not signed in to Azure. Terraform will fail unless credentials come from elsewhere."
  fi
fi

# --- guard rails -------------------------------------------------------------

# Every production-grade tier is protected, not just one named "prod".
case " prod production preprod uat " in
  *" $ENVIRONMENT "*) PROTECTED=1 ;;
  *) PROTECTED=0 ;;
esac

if [ "$ACTION" = "destroy" ] && [ "$PROTECTED" = "1" ] && [ "${I_REALLY_MEAN_IT:-0}" != "1" ]; then
  red "Refusing to destroy $ENVIRONMENT (protected tier)."
  red "Set I_REALLY_MEAN_IT=1 if this is genuinely intended."
  exit 1
fi

# --- build args --------------------------------------------------------------

ARGS=("-chdir=$ENV_DIR" "$ACTION")

case "$ACTION" in
  init)
    [ -f "$BACKEND_FILE" ] && ARGS+=("-backend-config=$BACKEND_FILE")
    ARGS+=("-input=false" "-upgrade")
    ;;
  plan)
    [ -f "$VAR_FILE" ] && ARGS+=("-var-file=$VAR_FILE")
    ARGS+=("-input=false" "-lock-timeout=5m" "-out=$ENV_DIR/tfplan")
    ;;
  apply)
    if [ -f "$ENV_DIR/tfplan" ]; then
      green "Applying the saved plan at tfplan."
      ARGS+=("tfplan")
    else
      yellow "No saved plan; applying from configuration."
      [ -f "$VAR_FILE" ] && ARGS+=("-var-file=$VAR_FILE")
      ARGS+=("-lock-timeout=5m")
      [ "${AUTO_APPROVE:-0}" = "1" ] && ARGS+=("-auto-approve")
    fi
    ARGS+=("-input=false")
    ;;
  destroy)
    [ -f "$VAR_FILE" ] && ARGS+=("-var-file=$VAR_FILE")
    ARGS+=("-lock-timeout=5m" "-input=false")
    [ "${AUTO_APPROVE:-0}" = "1" ] && ARGS+=("-auto-approve")
    ;;
  refresh|console)
    [ -f "$VAR_FILE" ] && ARGS+=("-var-file=$VAR_FILE")
    ;;
  fmt)
    ARGS=("fmt" "-recursive" "$REPO_ROOT")
    ;;
  show)
    [ -f "$ENV_DIR/tfplan" ] && ARGS+=("tfplan")
    ;;
esac

if [ ${#EXTRA_ARGS[@]} -gt 0 ]; then
  ARGS+=("${EXTRA_ARGS[@]}")
fi

# --- confirmation ------------------------------------------------------------

if { [ "$ACTION" = "apply" ] || [ "$ACTION" = "destroy" ]; } \
   && [ "$ENVIRONMENT" != "dev" ] && [ "${AUTO_APPROVE:-0}" != "1" ]; then
  echo ""
  yellow "About to run '$ACTION' against ${ENVIRONMENT}."
  read -r -p "Type the environment name ($ENVIRONMENT) to continue: " CONFIRM
  if [ "$CONFIRM" != "$ENVIRONMENT" ]; then
    yellow "Cancelled."
    exit 1
  fi
fi

# --- run ---------------------------------------------------------------------

export TF_INPUT=0
cyan "terraform ${ARGS[*]}"
echo ""
terraform "${ARGS[@]}"

echo ""
green "terraform $ACTION completed."

if [ "$ACTION" = "plan" ]; then
  echo ""
  cyan "Apply it with: ./scripts/tf.sh $ENVIRONMENT apply"
fi
