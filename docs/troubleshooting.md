# Troubleshooting

Errors you will actually hit, and what they mean. Azure error messages are usually
accurate but unhelpful about *which* setting caused the problem.

## Provider and schema

**`An argument named "x" is not expected here`**

The argument is a typed attribute rather than a nested block, or it was renamed in
azurerm 4.x. Check which:

```bash
python scripts/azurerm-schema.py type azurerm_<resource> <argument>
python scripts/azurerm-schema.py grep azurerm_<resource> '<fragment>'
```

Cases in azurerm 4.x that catch people out — these look like blocks but are typed
list-of-object attributes, so they must be *assigned*:

| Looks like a block | Actually a typed attribute |
|---|---|
| `azurerm_container_registry.network_rule_set` | list of objects |
| `azurerm_eventhub_namespace.network_rulesets` | list of objects |

Renamed or removed:

| Old | Current |
|---|---|
| `enable_https_traffic_only` | `https_traffic_only_enabled` |
| `enable_rbac_authorization` | `rbac_authorization_enabled` |
| `enable_auto_scaling` (node pools) | `auto_scaling_enabled` |
| `metric` (diagnostic settings) | `enabled_metric` |
| `azurerm_ai_services` | `azurerm_cognitive_account` with `kind = "AIServices"` |
| `azure_active_directory_role_based_access_control.managed` | removed entirely |
| `azurerm_eventhub_namespace.zone_redundant` | removed (now implicit) |

**`Sensitive values ... cannot be used as for_each arguments`**

Iterate the key set and look values up by key, which keeps the values sensitive:

```hcl
for_each = toset(nonsensitive(keys(var.secrets)))
value    = var.secrets[each.key].value
```

The same restriction applies to `count` — use `length(nonsensitive(keys(var.x)))`.

**`Inconsistent conditional result types ... map of object vs object`**

An object literal is not a map, and entries with different attributes present cannot
unify into one. Build the value with a `for` expression over a type-constrained
variable, which normalises every entry. See `local.default_subnets` in
`stacks/platform-foundation/main.tf`.

## Authentication and permissions

**`AuthorizationFailed` when creating a role assignment**

Contributor cannot create role assignments. The identity also needs **Role Based
Access Control Administrator**:

```bash
az role assignment create --assignee <client-id> \
  --role "Role Based Access Control Administrator" \
  --scope /subscriptions/<sub-id>
```

`bootstrap/scripts/new-pipeline-identity.ps1` grants this. Avoid Owner, which also
permits granting Owner.

**`PrincipalNotFound` on a role assignment**

A brand-new service principal has not replicated through Entra ID yet. Set
`principal_type = "ServicePrincipal"` so the provider skips the directory lookup —
this repo's `role-assignment` module exposes it — then re-run.

**`403 Forbidden` writing a Key Vault secret immediately after granting access**

Key Vault RBAC is eventually consistent. `modules/key-vault` absorbs this with
`time_sleep` when `grant_current_principal_admin` is set. Elsewhere, wait 30 seconds
and re-apply; the second apply succeeds.

**`AADSTS70021: No matching federated identity record found`**

The workload identity subject does not match exactly. It must be
`system:serviceaccount:<namespace>:<serviceaccount>`, and the issuer must be the
cluster's real OIDC issuer URL:

```bash
terraform -chdir=envs/dev output -json aks
az identity federated-credential list --identity-name <id-name> --resource-group <rg>
```

Also confirm the Kubernetes service account carries the
`azure.workload.identity/client-id` annotation with the matching client ID.

## Networking

**Private endpoint created, but traffic still goes over the public internet**

There is no private DNS zone group, so the FQDN still resolves publicly. See
[private-endpoints.md](private-endpoints.md). Verify from inside the VNet — the result
must be a 10.x address:

```bash
nslookup <service-fqdn>
```

**`Subnet ... is not valid for Bastion`**

The subnet must be named exactly `AzureBastionSubnet` and be /26 or larger. The same
class of hard rule applies to `GatewaySubnet`.

**`SubnetIsNotEmpty` when changing a delegation**

A delegated subnet cannot be re-delegated while resources sit in it. Remove the
resource first, or add a new subnet and migrate.

**Application Gateway backend shows Unhealthy but the app works**

The probe is sending the wrong Host header. For App Service and other multi-tenant
backends set `pick_host_name_from_backend = true` (the module default), otherwise the
backend returns 404 and the gateway reads that as unhealthy.

## Storage and state

**`AuthorizationPermissionMismatch` creating a blob container**

Container creation is a data-plane operation. Either the identity lacks **Storage Blob
Data Contributor**, or the account firewall is closed to the runner. With
`network_rules.default_action = "Deny"` the build agent's egress IP must appear in
`allowed_ip_rules`. This fails at apply, not at plan.

**`Error acquiring the state lock`**

Another apply is in flight, or a previous one died holding the lock. Confirm nothing is
running, then:

```powershell
./scripts/tf.ps1 -Env dev -Action unlock -LockId <id-from-the-error>
```

Never force-unlock while an apply might genuinely still be running — that corrupts
state.

**`Failed to get existing workspaces ... 403`**

The state storage account has shared key access disabled (which is correct), but your
`backend.hcl` is missing `use_azuread_auth = true`, or you lack Storage Blob Data
Contributor on the account.

## Service-specific

**AKS: `Changing property 'x' is not allowed`**

The node pool must be replaced in place, which requires
`temporary_name_for_rotation`. The `aks` module defaults it, so seeing this means it
was overridden to null.

**AKS: every plan wants to change the node count**

The cluster autoscaler owns the live count. The module sets
`ignore_changes = [default_node_pool[0].node_count]` for exactly this; keep it.

**PostgreSQL: `HA is not supported for this SKU`**

Burstable (`B_`) SKUs cannot do high availability. Move to `GP_` or `MO_`.

**PostgreSQL: cannot switch between public and private access**

Permanent at creation. You migrate to a new server.

**Cosmos: partition key changes**

The partition key is permanent. Choose one with high cardinality and even write
distribution before the first apply. (Separately, *AI Search* partition counts are
restricted to 1, 2, 3, 4, 6, or 12.)

**AI: `InsufficientQuota` deploying a model**

Model capacity is quota-bound per region per subscription, and a clean plan can still
fail here. Lower `capacity`, pick another region, or request more quota. Check what a
region actually offers:

```bash
az cognitiveservices account list-models \
  --name <account> --resource-group <rg> \
  --query "[].{model:model.name, version:model.version}" -o table
```

**Key Vault: `VaultAlreadyExists` after a destroy**

Soft delete keeps the name reserved for the retention window. Recover it, purge it
(only possible without purge protection), or use a different name:

```bash
az keyvault list-deleted --query "[].{name:name, purgeDate:properties.scheduledPurgeDate}" -o table
az keyvault recover --name <name>
```

## Diagnosing anything else

```bash
# Full provider debug log
TF_LOG=DEBUG terraform -chdir=envs/dev apply 2>&1 | tee tf-debug.log

# What Terraform believes exists
terraform -chdir=envs/dev state list
terraform -chdir=envs/dev state show <address>

# What Azure actually has
az resource list --resource-group <rg> --query "[].{name:name, type:type}" -o table

# Failed deployment operations Azure recorded
az deployment operation group list --resource-group <rg> --name <deployment> \
  --query "[?properties.provisioningState=='Failed']" -o json
```

When a resource exists in Azure but not in state, import it rather than deleting it:

```bash
terraform -chdir=envs/dev import <address> <azure-resource-id>
```
