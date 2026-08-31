# Cookbook

Recipes for the situations you actually land in. Each one is self-contained: the
commands, the files to edit, and the thing that usually goes wrong.

Windows commands use `scripts/tf.ps1`; the `scripts/tf.sh` equivalent is shown where
it differs beyond the obvious.

**Contents**

1. [Start on a brand new project](#1-start-on-a-brand-new-project)
2. [Land on an estate somebody else built](#2-land-on-an-estate-somebody-else-built)
3. [Adopt existing resources without recreating them](#3-adopt-existing-resources-without-recreating-them)
4. [Lift one module into an unrelated repo](#4-lift-one-module-into-an-unrelated-repo)
5. [Stand up AKS with secretless pods](#5-stand-up-aks-with-secretless-pods)
6. [Stand up an AI / RAG platform](#6-stand-up-an-ai--rag-platform)
7. [Add a service the library does not cover](#7-add-a-service-the-library-does-not-cover)
8. [Lock everything to private networking](#8-lock-everything-to-private-networking)
9. [Force all egress through a firewall](#9-force-all-egress-through-a-firewall)
10. [Give the team a stable outbound IP](#10-give-the-team-a-stable-outbound-ip)
11. [Add a new environment](#11-add-a-new-environment)
12. [Move a workload to another region](#12-move-a-workload-to-another-region)
13. [Rotate a leaked credential](#13-rotate-a-leaked-credential)
14. [Recover from a broken or lost state file](#14-recover-from-a-broken-or-lost-state-file)
15. [Hand the repo to somebody else](#15-hand-the-repo-to-somebody-else)

---

## 1. Start on a brand new project

```powershell
# 1. State backend. Once per subscription. Fills in every envs/*/backend.hcl.
./bootstrap/scripts/bootstrap-backend.ps1 -Location westeurope

# 2. Fill in the environment values.
#    envs/dev/terraform.tfvars: subscription_id, workload, location, address_space
#    Then the same for test and prod, with non-overlapping address spaces.

# 3. Foundation only. Leave every *_enabled flag false for the first apply.
./scripts/tf.ps1 -Env dev -Action init
./scripts/tf.ps1 -Env dev -Action plan
./scripts/tf.ps1 -Env dev -Action apply

# 4. Turn on one add-on at a time, planning between each.
```

Bash: `./bootstrap/scripts/bootstrap-backend.sh --location westeurope` then
`./scripts/tf.sh dev plan`.

Check nothing is left as a placeholder:

```bash
grep -rn "REPLACE_WITH_STATE_ACCOUNT\|00000000-0000-0000-0000-000000000000" envs/
```

**Usual mistake:** picking an `address_space` that overlaps something the estate
already peers to. Ask for the IPAM allocation before the first apply, because changing
it later means rebuilding the network and everything in it.

## 2. Land on an estate somebody else built

Before changing anything, find out what is there:

```bash
python scripts/discover-azure.py --output discovery.md
```

That produces a ranked "what to look at first" list, then sections for inventory,
internet exposure, privileged identities, governance, waste, and how much is under
Terraform at all. It is entirely read-only.

Narrow it when you only care about one thing:

```bash
python scripts/discover-azure.py --section exposure --section identity
python scripts/discover-azure.py --all-subscriptions --output estate.md
```

Then, in order:

1. Fix the **high** findings. They are exposure, not style: RDP open to the internet, a
   public AKS API server, anonymous blob access, a service principal holding Owner.
2. Find out where state lives. The `terraform` section guesses at state accounts. If
   there is none, there is no Terraform, and everything is click-ops.
3. Work out what you are allowed to touch. `az role assignment list --assignee <you>`.

## 3. Adopt existing resources without recreating them

```bash
# See what is importable
python scripts/import-existing.py --resource-group rg-legacy --dry-run

# Generate import blocks into a scratch workspace
python scripts/import-existing.py --resource-group rg-legacy --out-dir import-work

cd import-work
terraform init
terraform plan -generate-config-out=generated.tf   # Terraform writes the HCL for you
terraform plan                                     # iterate until 0 changes
```

A clean plan means state matches Azure. Then move the flat resources into module calls
using `moved` blocks, one at a time:

```hcl
moved {
  from = azurerm_storage_account.stlegacydata
  to   = module.storage.azurerm_storage_account.this
}
```

`moved` changes state addresses without touching Azure, so mistakes are recoverable.

**Rule:** never resolve a post-import diff by deleting the Azure resource. A diff means
your configuration differs from reality — change the configuration.

Sub-resources (subnets, NSG rules, role assignments) are deliberately not imported
standalone, because this repo manages them inside their parent module.

## 4. Lift one module into an unrelated repo

Every module is self-contained: four `.tf` files, no cross-module references, no
dependency on this repo's structure.

```bash
cp -r modules/postgresql-flexible /path/to/other-repo/modules/
```

Then read `modules/postgresql-flexible/README.md`, which lists every input, its type,
default, and what it costs you to change. The usage block at the top is
copy-pasteable.

The only module with dependencies on the others is nothing — the *stacks* compose
modules, the modules never compose each other. Two things to be aware of:

- Modules pin `azurerm >= 4.0, < 5.0`. If the target repo is on azurerm 3.x, the
  module will not work without changes; check
  `python scripts/azurerm-schema.py deprecated` against your version.
- Names come from the caller. There is no naming module dependency; you pass `name`.

## 5. Stand up AKS with secretless pods

In `envs/dev/terraform.tfvars`:

```hcl
aks_enabled = true
aks = {
  sku_tier = "Standard"

  default_node_pool = {
    vm_size                      = "Standard_D2s_v5"
    min_count                    = 2
    max_count                    = 4
    only_critical_addons_enabled = true   # keep system pool for system pods
  }

  additional_node_pools = {
    apps = { vm_size = "Standard_D4s_v5", min_count = 1, max_count = 6 }
  }

  # Lock the API server down. Without this it is open to the internet.
  api_server_authorized_ip_ranges = ["<your-office-cidr>", "<build-agent-ip>/32"]

  # Pods get Azure access with no stored secrets.
  workload_identities = {
    api = {
      namespace       = "payments"
      service_account = "api"
      role_assignments = {
        vault = { scope = "<key-vault-id>", role_definition_name = "Key Vault Secrets User" }
      }
    }
  }
}
```

Apply, then wire the Kubernetes side — this is the step Terraform cannot do for you:

```bash
terraform -chdir=envs/dev output -json aks   # read workload_identity_client_ids
```

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: api
  namespace: payments
  annotations:
    azure.workload.identity/client-id: "<client_id from the output>"
---
# and on the pod spec:
#   labels:
#     azure.workload.identity/use: "true"
```

**Usual mistake:** a mismatched subject. It must be exactly
`system:serviceaccount:<namespace>:<serviceaccount>`. A typo fails with `AADSTS70021`
and nothing more helpful.

Get credentials with `terraform -chdir=envs/dev output -raw` on the
`kubeconfig_command` field, or:

```bash
az aks get-credentials --resource-group <rg> --name <cluster> --overwrite-existing
```

## 6. Stand up an AI / RAG platform

```hcl
ai_enabled = true
ai = {
  # The runtime your application calls.
  model_deployments = {
    "gpt-4o-mini"            = { model_name = "gpt-4o-mini", capacity = 30 }
    "text-embedding-3-large" = { model_name = "text-embedding-3-large", capacity = 30 }
  }

  # Retrieval over your own documents.
  search_enabled      = true
  search_semantic_sku = "free"   # semantic reranking materially improves answers

  # The workbench for prompt flow and evaluation. Optional; slower to provision.
  foundry_hub_enabled = true
  foundry_projects    = { research = {} }

  # Your app's managed identity gets the runtime roles it needs.
  application_principal_ids = ["<app-identity-principal-id>"]
}
```

The stack wires the keyless path for you: the AI Services identity can query the search
index, and the search identity can call embedding models to vectorise documents. No API
keys change hands.

**Check model availability first.** Both capacity and model choice are region-specific:

```bash
az cognitiveservices account list-models \
  --name <account> --resource-group <rg> \
  --query "[].{model:model.name, version:model.version}" -o table
```

**Usual mistake:** a plan that succeeds and an apply that fails with
`InsufficientQuota`. Quota is per region per subscription and is not visible in the
plan. Lower `capacity` or request more.

## 7. Add a service the library does not cover

```
/az-module <service>
```

Or by hand, in this order:

```bash
# 1. Find the real schema. Never work from memory.
python scripts/azurerm-schema.py list '<service>'
python scripts/azurerm-schema.py deprecated '<service>'      # is the obvious resource dead?
python scripts/azurerm-schema.py attrs azurerm_<resource> --depth 1
python scripts/azurerm-schema.py type azurerm_<resource> <ambiguous-arg>

# 2. Copy the shape of the closest existing module.
cp -r modules/redis modules/<new>

# 3. Verify
terraform fmt modules/<new>
terraform -chdir=modules/<new> init -backend=false
terraform -chdir=modules/<new> validate

# 4. Document
python scripts/gen-module-docs.py modules/<new>
```

Then `/az-add-service <new> into <stack>` to make it reachable from tfvars.

Add a naming abbreviation to `modules/naming/main.tf` if the resource type is new.

## 8. Lock everything to private networking

Three things must all be true, and missing any one of them fails silently:

```hcl
# 1. Create and link the DNS zones. Use the friendly handles, never raw zone names.
private_dns_zones = ["blob", "key_vault", "postgresql", "cosmos_sql", "container_registry"]

# 2. Turn on private endpoints for the data services.
data = {
  private_endpoints_enabled = true
}

# 3. Close public access on each service (module inputs), and add your runner's
#    egress IP to the firewall so Terraform itself can still reach the data plane.
key_vault_allowed_ip_rules = ["<build-agent-ip>/32"]
```

Then verify from *inside* the VNet — this is the step people skip:

```bash
nslookup <account>.blob.core.windows.net
# Must return a 10.x address. A public IP means DNS is not wired and traffic is
# still leaving the VNet, even though the private endpoint exists.
```

[private-endpoints.md](private-endpoints.md) has the subresource and zone name for 35+
services.

**Watch out:** closing a storage account's firewall also locks Terraform out of the
data plane, so container creation fails at apply. Add the runner IP first.

## 9. Force all egress through a firewall

```hcl
module "spoke_routes" {
  source = "../../modules/route-table"

  name                = "rt-spoke-egress"
  resource_group_name = module.foundation.resource_group_name
  location            = module.foundation.location
  tags                = module.foundation.tags

  # Stop on-premises routes learned via BGP from bypassing the firewall.
  bgp_route_propagation_enabled = false

  routes = {
    default = {
      address_prefix      = "0.0.0.0/0"
      next_hop_type       = "VirtualAppliance"
      next_hop_ip_address = "10.0.1.4"   # firewall private IP
    }
  }
}
```

Attach it by passing `route_table_id` on the relevant subnet in the foundation's
`subnets` map.

**If the subnet holds AKS**, you must also set `outbound_type = "userDefinedRouting"`
on the cluster, and the firewall must already allow the AKS required egress FQDNs.
Otherwise nodes never reach Ready and the cluster creation times out after ~20 minutes
with nothing useful in the error.

## 10. Give the team a stable outbound IP

Partners that allow-list your egress need it to stop changing:

```hcl
module "egress" {
  source = "../../modules/nat-gateway"

  name                = "ng-payments-prod"
  resource_group_name = module.foundation.resource_group_name
  location            = module.foundation.location
  tags                = module.foundation.tags

  zones = ["1"]

  # A contiguous prefix is easier for a partner to allow-list than four addresses.
  public_ip_prefix_length = 30
}
```

Attach via `nat_gateway_id` on the subnets that need it.

Sizing: each public IP gives 64,512 SNAT ports. The module's `total_snat_ports` output
tells you what you have; compare it against peak concurrent outbound connections. SNAT
exhaustion presents as intermittent connection timeouts, not as an obvious error.

A NAT gateway is **zonal, not zone-redundant**. To survive a zone failure, deploy one
per zone and attach each to that zone's subnets.

## 11. Add a new environment

Environments are copies. Say you want `staging`:

```bash
mkdir envs/staging
cp envs/dev/{versions.tf,variables.tf,variables-addons.tf,main.tf,outputs.tf} envs/staging/
cp envs/dev/backend.hcl envs/staging/
cp envs/test/terraform.tfvars envs/staging/    # start from test, not dev
```

Then edit `envs/staging/`:

- `backend.hcl`: `key = "<workload>/staging.tfstate"`
- `terraform.tfvars`: `environment = "stg"`, a non-overlapping `address_space`, its own
  `subscription_id`

`stg` is already an accepted value in the naming module's environment validation.

Add the stage to `pipelines/azure-pipelines.yml` (copy the Test stage) or the matrix in
`.github/workflows/terraform.yml`, and create the matching ADO/GitHub Environment with
its approval gate.

Then `/az-verify`, which checks the env roots are still in sync.

## 12. Move a workload to another region

There is no in-place region move in Azure. What you actually do:

1. Add a second environment pointing at the new region, with its own address space and
   state key (recipe 11).
2. Apply it. You now have both.
3. Migrate data — this is the hard part and is service-specific: geo-restore for
   PostgreSQL, `azcopy` for storage, Cosmos multi-region then failover.
4. Cut traffic over (DNS, Front Door, Application Gateway).
5. Destroy the old environment once you are certain.

Do not try to change `location` in an existing tfvars. Terraform will attempt to
destroy and recreate everything, in dependency order, with data loss.

## 13. Rotate a leaked credential

**A pipeline client secret:**

```powershell
# Creates a new secret and leaves the old one until you delete it.
./bootstrap/scripts/new-pipeline-identity.ps1 -AuthMode Secret `
    -DisplayName sp-terraform-payments -ExistingClientId <client-id> -SkipAppCreation
```

Update the variable group, verify a pipeline run, then delete the old credential:

```bash
az ad app credential list --id <client-id>
az ad app credential delete --id <client-id> --key-id <old-key-id>
```

Better: move that service connection to workload identity federation and delete the
secret permanently. Then there is nothing to rotate.

**A storage account key:** if the account came from this repo it has
`shared_access_key_enabled` available; set it to `false` and use Entra ID. If you must
rotate: `az storage account keys renew --account-name <n> --key primary`.

**A Key Vault secret:** rotate at source, then let consumers re-read. Anything using
`@Microsoft.KeyVault(SecretUri=...)` without a version pin picks up the new value
within a day, or immediately on restart.

**A VM password or SSH key generated by this repo:** it is in state *and* in Key Vault.
Rotate the real credential, then treat the state file as compromised too — state
containing secrets is why the state account has no public access and no shared keys.

## 14. Recover from a broken or lost state file

The state account created by the bootstrap script has blob versioning and 30-day soft
delete on, which is what makes this recoverable.

**Deleted or corrupted state:**

```bash
# List versions of the state blob
az storage blob list --account-name <state-account> --container-name tfstate \
  --prefix <workload>/<env>.tfstate --include v --auth-mode login \
  --query "[].{name:name, version:versionId, modified:properties.lastModified}" -o table

# Restore a version by copying it back over the current blob
az storage blob copy start --account-name <state-account> \
  --destination-container tfstate --destination-blob <workload>/<env>.tfstate \
  --source-uri "https://<state-account>.blob.core.windows.net/tfstate/<workload>/<env>.tfstate?versionId=<version>" \
  --auth-mode login
```

**Stuck lock:**

```powershell
./scripts/tf.ps1 -Env dev -Action unlock -LockId <id-from-the-error>
```

Confirm no apply is genuinely running first. Force-unlocking a live apply corrupts
state properly.

**State drifted from reality:** `terraform plan -refresh-only` shows what Azure says
versus what state believes, without proposing changes. Then `terraform apply
-refresh-only` to accept reality, or fix the configuration.

**Never** hand-edit a state file. Use `terraform state mv`, `terraform state rm` and
`import` blocks, all of which are reviewable.

## 15. Move a workload from Container Apps to AKS

A common trajectory: a team starts on ACA because it is fast, then moves to AKS when
they need DaemonSets, custom admission control, GPU nodes, or an existing Helm estate.

**Do not flip a switch.** Run both, shift traffic, then remove the old one. The whole
point is that you can go back on Tuesday afternoon.

### Before you start, be honest about why

ACA is not a worse AKS -- it is a different trade. You lose scale-to-zero, managed
revisions and per-app ingress, and you take on cluster upgrades, node patching and
capacity planning. If the reason is "we need Kubernetes", that is not a reason. Good
reasons: DaemonSets, custom operators, GPU scheduling, network policy beyond what ACA
offers, or an existing Helm and platform-engineering investment.

### 1. Stand up AKS alongside, changing nothing

```hcl
# terraform.tfvars -- ACA stays exactly as it is
apps_enabled = true
apps = {
  container_apps_enabled = true      # unchanged, still serving traffic
  container_apps         = { api = { image = "crx.azurecr.io/api:1.4.0", target_port = 8080 } }
}

aks_enabled = true                    # new, serving nothing yet
aks = {
  sku_tier          = "Standard"
  registry_enabled  = false           # reuse the registry ACA already pulls from
  default_node_pool = { vm_size = "Standard_D4s_v5", min_count = 2, max_count = 6 }
}
```

Both stacks share the foundation, so they are in one VNet, one Key Vault, one Log
Analytics workspace from the start. That is what makes the cutover boring.

Point AKS at the existing registry rather than making a second one:

```hcl
aks = {
  registry_enabled      = false
  existing_registry_ids = ["<registry resource id from your ACA setup>"]
}
```

### 2. Translate the app configuration

The mapping is mostly mechanical:

| Container Apps | Kubernetes |
|---|---|
| `container_apps.<app>.image` | container image in a Deployment |
| `target_port` | `containerPort` and Service port |
| `min_replicas` / `max_replicas` | HPA min/max (or KEDA `ScaledObject`) |
| `env` | `env:` |
| `secret_env` + `secrets` | Secret + `secretKeyRef`, or the Key Vault CSI driver |
| `ingress.external_enabled` | Ingress or LoadBalancer Service |
| `http_scale_rule.concurrent_requests` | KEDA HTTP scaler |
| managed identity on the app | workload identity federated to a service account |
| `liveness_probe_path` | `livenessProbe.httpGet.path` |

Two that are not mechanical:

- **Scale to zero.** ACA does it natively; on AKS you need KEDA. Set
  `aks = { keda_enabled = true }`. Expect different cold-start behaviour.
- **Identity.** An ACA app's identity is per-app. On AKS you federate a managed
  identity to a Kubernetes service account, so the same Azure grants need re-pointing:

```hcl
aks = {
  workload_identities = {
    api = {
      namespace       = "payments"
      service_account = "api"
      role_assignments = {
        vault = { scope = "<key-vault-id>", role_definition_name = "Key Vault Secrets User" }
      }
    }
  }
}
```

Then annotate the service account with the client ID from the
`workload_identity_client_ids` output. The subject must match
`system:serviceaccount:payments:api` exactly -- a typo fails with an opaque
token-exchange error, not a helpful one.

### 3. Verify AKS privately before any traffic moves

Reach it inside the cluster, with ACA still serving everyone:

```bash
az aks get-credentials --resource-group <rg> --name <cluster>
kubectl run curl --rm -it --image=curlimages/curl --   curl -s http://api.payments.svc.cluster.local:8080/healthz
```

Confirm the pod gets an Azure token (this is the step that usually fails first):

```bash
kubectl exec deploy/api -n payments --   env | grep AZURE_   # AZURE_CLIENT_ID and AZURE_FEDERATED_TOKEN_FILE must be present
```

### 4. Shift traffic gradually

Put Application Gateway in front of both and weight it, or move DNS in stages. With
the app-platform stack you can name both as backends:

```hcl
apps = {
  application_gateway_enabled = true
  application_gateway_sites = {
    api = {
      priority      = 100
      backend_fqdns = ["<aks ingress fqdn>"]
      probe_path    = "/healthz"
    }
  }
}
```

Watch for the whole soak, not just the first ten minutes: error rate, p99 latency, pod
restarts, and cost. Cold-start behaviour and memory limits are where ACA-to-AKS moves
usually go wrong, and neither shows up immediately.

### 5. Decommission ACA only once you are sure

Give it at least one full business cycle -- a week including a month-end if your
traffic has one.

```hcl
apps = {
  container_apps_enabled = false      # plan will show the environment being destroyed
}
```

Read that plan properly. Deleting a Container Apps environment is not reversible, and
until you run it the rollback is a one-line revert.

### Rollback at any point before step 5

Point the gateway or DNS back at ACA. It is still running, still current, still
identical to what it was. That is the entire reason for the overlap.


## 16. Hand the repo to somebody else

What they need, in order:

1. `README.md` — what this is, and the three commands to get going.
2. `docs/CATALOG.md` — where everything is.
3. `CLAUDE.md` — the conventions, and the Azure traps encoded in the modules.
4. Access: the subscription, the state account (Storage Blob Data Contributor), and the
   ADO project or GitHub repo.

Then have them run, on their own machine, in this order:

```bash
az login
python scripts/azurerm-schema.py refresh     # builds the local schema cache
/az-verify                                   # proves the checkout is sound
python scripts/discover-azure.py             # shows them the estate
./scripts/tf.sh dev plan                     # should be a no-op plan
```

A no-op plan on a fresh checkout is the real handover test: it proves their
credentials, the backend, and the configuration all agree.
