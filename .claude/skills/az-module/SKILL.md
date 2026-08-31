---
name: az-module
description: Scaffold a new single-purpose Terraform module for an Azure service, following this repo's conventions and verified against the real azurerm provider schema. Use when asked to add support for an Azure service the module library does not cover yet.
---

# Add a module

Argument is the service, e.g. `redis`, `service-bus`, `front-door`, `api-management`.

## 1. Find the real schema first

Do this before writing any HCL. Do not work from memory — azurerm renames arguments
between versions and converts blocks into typed attributes.

```bash
python scripts/azurerm-schema.py list '<service-fragment>'
python scripts/azurerm-schema.py attrs azurerm_<resource> --depth 1
python scripts/azurerm-schema.py deprecated '<service-fragment>'
```

Check the deprecation output. If the obvious resource is deprecated, use its
replacement — `azurerm_ai_services` is deprecated in favour of
`azurerm_cognitive_account`, for instance.

For any argument you are unsure is a block or an attribute:

```bash
python scripts/azurerm-schema.py type azurerm_<resource> <argument>
```

## 2. Create the four files

`modules/<name>/` gets exactly `versions.tf`, `variables.tf`, `main.tf`, `outputs.tf`.

**versions.tf** — declare only the providers actually used:

```hcl
terraform {
  required_version = ">= 1.9"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 4.0, < 5.0"
    }
  }
}
```

**variables.tf** — standard inputs first (`name`, `resource_group_name`, `location`,
`tags`), then service-specific ones. Every variable needs a `description` that carries
the decision, not the type:

- Say when a setting is **irreversible** or fixed at creation.
- Say which **SKU tier** a feature requires.
- Say what the **secure choice** is and what it costs in convenience.
- Add `validation` blocks for enumerated values and Azure name rules.

**main.tf** — open with a comment stating the module's opinions and the traps it
handles. Then:

- `resource "azurerm_x" "this"` for the primary resource.
- `dynamic` blocks for optional nested blocks; assigned values for typed attributes.
- Gate SKU-restricted features behind a `local` so they are skipped rather than
  failing at apply.
- Optional `log_analytics_workspace_id` input driving a
  `azurerm_monitor_diagnostic_setting` (use `enabled_log` and `enabled_metric`;
  `metric` is deprecated).
- `lifecycle { ignore_changes = [...] }` for anything another system owns.

**outputs.tf** — `id`, `name`, the endpoint or FQDN, `identity_principal_id` via
`try(...)`, and any credential marked `sensitive = true`.

## 3. Register the name

If the resource type is new, add an abbreviation to `dashed_abbrev` (or
`compact_abbrev` for names that forbid dashes) in `modules/naming/main.tf`.

## 4. Verify

```bash
terraform fmt modules/<name>
terraform -chdir=modules/<name> init -backend=false
terraform -chdir=modules/<name> validate
```

Fix every error before reporting done. `validate` checks argument names against the
provider, so it catches exactly the class of mistake that matters here.

## 5. Offer the wiring

Do not silently wire the module into stacks and envs. Say which stack it belongs in
(`data-platform`, `app-platform`, and so on) and offer to add it with `/az-add-service`.

## Reference modules

Read one of these before starting; matching an existing shape beats inventing one:

- `modules/storage-account` — firewall gating, data-plane children, secure defaults
- `modules/aks` — large surface, many optional blocks, cross-resource RBAC
- `modules/postgresql-flexible` — generated credentials into Key Vault, permanent choices
- `modules/private-endpoint` — small and focused
