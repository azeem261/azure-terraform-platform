#!/usr/bin/env bash
# Creates a new environment root by cloning an existing one.
#
# Environment roots are deliberately identical except for terraform.tfvars,
# backend.hcl, and the prod provider features block. Copying by hand is how they drift
# apart, so this does it mechanically.
#
# Usage:
#   ./scripts/new-environment.sh --name qa --address-space 10.40.0.0/16
#   ./scripts/new-environment.sh --name uat --from prod --address-space 10.50.0.0/16
#
# Options:
#   --name           Environment name: 2-8 lowercase alphanumeric chars.
#   --from           Environment to clone. Default dev. Clone from prod for UAT or
#                    preprod, so you inherit the protective settings not dev's.
#   --address-space  VNet CIDR. Must not overlap any other environment.
#   --state-key      Backend state key. Default <workload>/<name>.tfstate.
#
# After running it you still need to set subscription_id, confirm the address space,
# and review sizing -- a UAT environment should usually mirror prod, not dev.

set -euo pipefail

NAME=""
FROM="dev"
ADDRESS_SPACE=""
STATE_KEY=""

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

cyan() { printf '\033[36m==> %s\033[0m\n' "$1"; }
green() { printf '\033[32m    %s\033[0m\n' "$1"; }
yellow() { printf '\033[33m    %s\033[0m\n' "$1"; }
red() { printf '\033[31m    %s\033[0m\n' "$1"; }

usage() { sed -n '2,21p' "${BASH_SOURCE[0]}" | sed 's/^# \?//'; exit 1; }

while [ $# -gt 0 ]; do
  case "$1" in
    --name) NAME="$2"; shift 2 ;;
    --from) FROM="$2"; shift 2 ;;
    --address-space) ADDRESS_SPACE="$2"; shift 2 ;;
    --state-key) STATE_KEY="$2"; shift 2 ;;
    -h|--help) usage ;;
    *) red "Unknown argument: $1"; usage ;;
  esac
done

[ -n "$NAME" ] || { red "--name is required"; usage; }

if ! printf '%s' "$NAME" | grep -Eq '^[a-z0-9]{2,8}$'; then
  red "Environment name '$NAME' is invalid: use 2-8 lowercase alphanumeric characters."
  exit 1
fi

SOURCE_DIR="$REPO_ROOT/envs/$FROM"
TARGET_DIR="$REPO_ROOT/envs/$NAME"

[ -d "$SOURCE_DIR" ] || { red "Source environment not found: envs/$FROM"; exit 1; }
[ -d "$TARGET_DIR" ] && { red "envs/$NAME already exists. Delete it first if you mean to recreate it."; exit 1; }

cyan "Creating envs/$NAME from envs/$FROM"
mkdir -p "$TARGET_DIR"

# --- shared files, copied verbatim -------------------------------------------
# These four MUST stay byte-identical across environments. /az-verify checks it.

for f in main.tf variables.tf variables-addons.tf outputs.tf versions.tf; do
  [ -f "$SOURCE_DIR/$f" ] || { red "Missing $f in envs/$FROM"; exit 1; }
  cp "$SOURCE_DIR/$f" "$TARGET_DIR/$f"
  green "copied $f"
done

# --- backend.hcl -------------------------------------------------------------

WORKLOAD=$(grep -oE 'key\s*=\s*"[^/]+/' "$SOURCE_DIR/backend.hcl" | sed -E 's/.*"([^\/]+)\/.*/\1/' || echo "workload")
[ -n "$STATE_KEY" ] || STATE_KEY="${WORKLOAD}/${NAME}.tfstate"

# Keep prod-tier state in its own container; everything else shares the default.
case "$NAME" in
  prod|preprod) CONTAINER="tfstate-prod" ;;
  *) CONTAINER="tfstate" ;;
esac

{
  echo "# Backend configuration for the $NAME environment."
  tail -n +2 "$SOURCE_DIR/backend.hcl"
} | sed -E \
    -e "s|^key .*|key                  = \"$STATE_KEY\"|" \
    -e "s|^container_name .*|container_name       = \"$CONTAINER\"|" \
  > "$TARGET_DIR/backend.hcl"

green "wrote backend.hcl (key: $STATE_KEY, container: $CONTAINER)"

# --- terraform.tfvars --------------------------------------------------------

UPPER_NAME=$(printf '%s' "$NAME" | tr '[:lower:]' '[:upper:]')

{
  cat <<HEADER
# $UPPER_NAME environment.
#
# Cloned from $FROM. Before the first apply, set:
#   - subscription_id      (still the placeholder unless you already changed it)
#   - address_space        (must not overlap any other environment)
#   - sizing               (a UAT or staging environment should mirror prod, not dev)
#
# Apply with:  ./scripts/tf.sh $NAME plan

HEADER
  # Drop the source file's own header comment block.
  tail -n +6 "$SOURCE_DIR/terraform.tfvars"
} > "$TARGET_DIR/terraform.tfvars.tmp"

sed -E "s|^environment = .*|environment = \"$NAME\"|" "$TARGET_DIR/terraform.tfvars.tmp" > "$TARGET_DIR/terraform.tfvars"
rm -f "$TARGET_DIR/terraform.tfvars.tmp"

if [ -n "$ADDRESS_SPACE" ]; then
  sed -i.bak -E "s|^address_space = .*|address_space = [\"$ADDRESS_SPACE\"]|" "$TARGET_DIR/terraform.tfvars"
  rm -f "$TARGET_DIR/terraform.tfvars.bak"
fi

green "wrote terraform.tfvars"

# --- report ------------------------------------------------------------------

echo ""
cyan "envs/$NAME created"
echo ""
echo "Next:"
echo "  1. Edit envs/$NAME/terraform.tfvars"
echo "       subscription_id, address_space, sizing"
if [ -z "$ADDRESS_SPACE" ]; then
  yellow "     No --address-space given: it still has ${FROM}'s range, which WILL overlap."
fi
echo "  2. Confirm envs/$NAME/backend.hcl points at your state account"
echo "  3. terraform -chdir=envs/$NAME init -backend-config=backend.hcl"
echo "  4. ./scripts/tf.sh $NAME plan"
echo ""
cyan "Then wire it into CI:"
echo "  - pipelines/azure-pipelines.yml: add a stage for $NAME"
echo "  - Azure DevOps: create an Environment named $NAME, with approvals if it is a"
echo "    gated tier (uat, preprod, prod)"
echo ""
green "The tf wrapper discovers environments automatically, so no edit is needed there."
echo ""
