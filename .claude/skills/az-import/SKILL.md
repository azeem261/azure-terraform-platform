---
name: az-import
description: Bring existing Azure resources under Terraform management without deleting or recreating them, using native import blocks. Use for brownfield estates, click-ops resources, or anything that exists in Azure but not in state.
---

# Import existing resources

For the common brownfield case: it exists in Azure, it is not in state, and it must not
be recreated.

Uses Terraform's native `import` blocks (1.5+) with `-generate-config-out`, which is
safer than `terraform import` commands: the blocks are version-controlled, visible in
the plan before anything happens, and Terraform writes the initial HCL from real
resource state.

## Steps

**1. See what is importable.**

```bash
python scripts/import-existing.py --resource-group <rg> --dry-run
```

It prints what maps to a Terraform type and what it skipped, with reasons. Sub-resources
(subnets, NSG rules, role assignments) are deliberately skipped because this repo
manages them inside a parent module.

**2. Generate the workspace.**

```bash
python scripts/import-existing.py --resource-group <rg> --out-dir import-work
```

Narrow with repeated `--type` filters (`--type storage --type vault`) when a resource
group is large.

**3. Let Terraform write the config.**

```bash
cd import-work
terraform init
terraform plan -generate-config-out=generated.tf
```

`generated.tf` is verbose and contains read-only fields. It is a starting point.

**4. Iterate to a clean plan.**

```bash
terraform plan   # goal: 0 to add, 0 to change, 0 to destroy
```

A clean plan means state matches Azure.

**5. Move into modules.**

Replace the flat resources with module calls, using `moved` blocks so state follows:

```hcl
moved {
  from = azurerm_storage_account.stlegacydata
  to   = module.storage.azurerm_storage_account.this
}
```

One resource at a time, planning between each. `moved` changes state addresses without
touching Azure, so a mistake is recoverable.

## The rule that matters

**Never resolve a post-import diff by deleting the Azure resource.** A diff means the
configuration differs from reality. Change the configuration.

If the plan wants to destroy and recreate something after import, stop and work out
which attribute forces replacement (the plan marks it `# forces replacement`). It is
usually a genuinely immutable field — location, a partition key, a delegated subnet —
which means the resource cannot be adopted as configured, and you adjust the config to
match what exists.

## Order

Import the resource group before its contents. The script puts it first automatically.

## When a type has no mapping

`scripts/import-existing.py` reports it as skipped. Either add the mapping to
`TYPE_MAP` in that script, or if this repo has no module for it either, use
`/az-module <service>` first.
