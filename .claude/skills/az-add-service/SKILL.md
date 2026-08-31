---
name: az-add-service
description: Wire an existing module into a stack and expose it through all three environment roots. Use when a module exists but is not reachable from tfvars yet, or when adding a service to an existing stack.
---

# Expose a service end to end

A module is only useful once an environment can turn it on from tfvars. This threads
one service through all four layers.

Argument: the module and target stack, e.g. `redis into data-platform`.

## 1. Confirm the module is ready

```bash
ls modules/<module>
terraform -chdir=modules/<module> init -backend=false && terraform -chdir=modules/<module> validate
```

If it does not exist, stop and use `/az-module` first.

## 2. Add it to the stack

In `stacks/<stack>/`:

**variables.tf** — a `<service>_enabled` bool defaulting to `false`, plus the settings
the stack should expose. Keep the surface small: the knobs an environment genuinely
varies, not every module input.

**main.tf** — the module call:

```hcl
module "<service>" {
  source = "../../modules/<module>"
  count  = var.<service>_enabled ? 1 : 0

  name                = var.foundation.names["<naming_key>"]
  resource_group_name = var.foundation.resource_group_name
  location            = var.foundation.location
  tags                = var.foundation.tags

  # service-specific settings ...

  log_analytics_workspace_id = var.foundation.log_analytics_workspace_id
}
```

If `<naming_key>` is not in `modules/naming/main.tf`, add it there.

**Cross-service RBAC** goes into the stack's grants local, not the module.

**outputs.tf** — endpoints and IDs via `try(module.<service>[0].x, null)`.

## 3. Expose it in every environment

Edit `envs/dev` only, then copy to the others.

**variables-addons.tf** — add the fields to the relevant stack's settings object. Every
field `optional()` with a default matching the stack default.

**main.tf** — pass them through in the existing `module` block.

**outputs.tf** — add to that stack's output object.

Then propagate, because all three roots must be identical:

```bash
for e in test prod; do
  cp envs/dev/main.tf envs/dev/variables.tf envs/dev/variables-addons.tf envs/dev/outputs.tf envs/$e/
done
```

## 4. Set per-environment values

`terraform.tfvars` is the only place environments should differ. Size it down in dev,
up in prod:

```hcl
data_enabled = true
data = {
  <service>_enabled = true
  <service>_sku     = "Basic"   # dev
}
```

## 5. Verify

Run `/az-verify`. It checks formatting, validates every directory, and confirms the
three env roots are still in sync.

Then confirm the toggle actually works by planning with it off and on — with it off,
the plan must show no resources for this service.
