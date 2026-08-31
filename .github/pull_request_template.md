## What and why

<!-- What changes, and what problem it solves. -->

## Plan output

<!--
Paste the relevant part of the plan, or point at the pipeline run.
Anything under "must be replaced" or "will be destroyed" needs an explicit note
about why it is safe.
-->

## Checklist

- [ ] `/az-verify` passes (fmt, validate, provider declarations, env drift, docs)
- [ ] Plan reviewed for **destructive** changes; any replacement is intentional and safe
- [ ] Change applied to **all three** env roots if it touched `envs/*/main.tf` or variables
- [ ] Module READMEs regenerated if any variable or output description changed
- [ ] New azurerm arguments verified against the schema, not from memory
      (`python scripts/azurerm-schema.py`)
- [ ] No secrets, subscription IDs or tenant IDs in the diff

## Irreversible settings

- [ ] This change touches none of the permanent-at-creation settings in
      [docs/CATALOG.md](docs/CATALOG.md#things-that-are-permanent-once-created)
- [ ] Or: it does, and here is why that is intended and what the rollback is:
