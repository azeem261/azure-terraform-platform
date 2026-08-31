---
name: az-plan
description: Run a Terraform plan for an environment (dev, test or prod) and explain the diff in plain terms, flagging anything destructive. Use when asked to plan, preview, or check what a change would do to Azure.
---

# Plan an environment

Produce a plan and explain it. Argument is the environment: `dev`, `test`, or `prod`.
Default to `dev` if none is given.

## Before planning

1. **Confirm the signed-in subscription matches the target.** The wrapper script does
   this, which is the main reason to use it rather than raw terraform:

   ```bash
   az account show --query "{name:name, id:id}" -o json
   grep subscription_id envs/<env>/terraform.tfvars
   ```

   If they differ, stop and tell the user which subscription they are in and the
   command to switch. Do not plan against the wrong subscription.

2. **Check the backend is bootstrapped.** If `envs/<env>/backend.hcl` still contains
   `REPLACE_WITH_STATE_ACCOUNT`, stop: the state backend does not exist yet. Point at
   `bootstrap/scripts/bootstrap-backend.ps1` and `/az-onboard`.

## Planning

```powershell
./scripts/tf.ps1 -Env <env> -Action init
./scripts/tf.ps1 -Env <env> -Action plan
```

If the wrapper is unavailable, the equivalent is:

```bash
terraform -chdir=envs/<env> init -backend-config=backend.hcl -input=false
terraform -chdir=envs/<env> plan -var-file=terraform.tfvars -out=tfplan
```

## Explaining the result

Do not paste the raw plan. Summarise:

1. **Counts** — how many to add, change, destroy.
2. **Destructive changes first.** Anything under `must be replaced` or
   `will be destroyed` leads the summary. For each, say *why* Terraform wants to
   replace it (which attribute forces replacement — the plan marks it
   `# forces replacement`) and whether the data on it survives. Replacing a
   PostgreSQL server or a storage account is data loss; replacing a NIC is not.
3. **Grouped by area** — network, compute, data, AI, identity — not resource by
   resource.
4. **Anything surprising**, especially changes the user did not ask for. Spurious
   drift usually means a missing `lifecycle { ignore_changes = [...] }` where Azure or
   an autoscaler owns the value.

If the plan is empty, say so plainly — that is often the correct and useful answer.

## Applying

Never apply without being asked. When asked:

```powershell
./scripts/tf.ps1 -Env <env> -Action apply
```

This applies the saved `tfplan`, so what runs is what was reviewed. For `test` and
`prod` the script requires typing the environment name; let the user do that rather
than trying to bypass it.
