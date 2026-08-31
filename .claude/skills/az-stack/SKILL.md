---
name: az-stack
description: Create a new composable Terraform stack that wires existing modules into a working platform, following this repo's foundation-object convention. Use when asked to add a new stack or a new grouping of Azure services.
---

# Add a stack

Argument is the stack name, e.g. `messaging-platform`, `analytics-platform`.

A stack solves a whole problem by composing modules. It does not define resources
directly — if you need a resource no module covers, add the module first
(`/az-module`).

## Shape

`stacks/<name>/` gets `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`.

**Take one `foundation` object**, never loose inputs. Copy the type from an existing
stack and keep only the fields you use:

```hcl
variable "foundation" {
  description = "Output of the platform-foundation stack. See stacks/aks-platform/variables.tf for how to build this object in an env root."
  type = object({
    resource_group_name        = string
    location                   = string
    tags                       = map(string)
    names                      = map(string)
    subnet_ids                 = map(string)
    log_analytics_workspace_id = optional(string)
    key_vault_id               = optional(string)
  })
}
```

**Every service is individually toggleable** with a `*_enabled` bool and
`count = var.x_enabled ? 1 : 0`. A stack with everything off must plan clean and
create nothing.

**Names come from the foundation**, never from string interpolation:

```hcl
name = var.foundation.names["eventhub_namespace"]
```

**Cross-service RBAC belongs in the stack**, not the modules — that is much of the
value a stack adds. Collect grants into locals and pass them to one
`modules/role-assignment` call, so all of the stack's RBAC is readable in one place.
See the `cross_service_grants` local in `stacks/ai-platform/main.tf`.

**Outputs use `try(module.x[0].y, null)`** so a disabled service yields `null`
instead of an error.

## Wire it into the environments

A stack is not finished until all three env roots can use it. For each of
`envs/dev`, `envs/test`, `envs/prod`:

1. Add `<name>_enabled` and a `<name>` settings object to `variables-addons.tf`. Every
   field optional with a default, mirroring the stack's variables.
2. Add the `module` block to `main.tf`, passing `local.foundation` and the settings.
3. Add outputs to `outputs.tf`, wrapped in the `var.<name>_enabled ? {...} : null`
   pattern used by the existing add-ons.

**All three env roots must stay byte-identical** in these files. Edit `envs/dev`, then
copy:

```bash
for e in test prod; do
  cp envs/dev/main.tf envs/dev/variables.tf envs/dev/variables-addons.tf envs/dev/outputs.tf envs/$e/
done
```

Then set per-environment values in each `terraform.tfvars` — that is the only place
environments should differ.

## Verify

```bash
terraform fmt -recursive .
terraform -chdir=stacks/<name> init -backend=false && terraform -chdir=stacks/<name> validate
for e in dev test prod; do
  terraform -chdir=envs/$e init -backend=false >/dev/null && terraform -chdir=envs/$e validate
done
```

Or just run `/az-verify`.
