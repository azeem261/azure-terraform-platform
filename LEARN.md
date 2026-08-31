# Learn this by doing

Eight lessons. **Lessons 1–6 need no Azure account, no internet, and no credentials** —
you can do them tonight, on a plane, before you have access to anything. They cost
nothing and cannot break anything.

Lessons 7–8 need a real subscription.

Do them in order. Each is 10–15 minutes. Type the commands yourself rather than
copy-pasting; the point is the muscle memory.

---

## Lesson 1 — Prove your tools work

```bash
terraform version
az version
python --version
```

You need Terraform ≥ 1.9 and Python 3. `az` only matters from Lesson 7.

Now check the whole repo is sound:

```bash
terraform fmt -check -recursive .
```

Silence means everything is formatted. That is the only "no news is good news" command
in this repo, and you will run it before every commit.

**Concept:** Terraform is a single binary. It reads `.tf` files, works out what needs
to change, and calls Azure's API. That's all it is.

---

## Lesson 2 — Run a module and watch it produce nothing

The naming module has **zero providers** — no Azure, no network. It only computes.
That makes it the safest thing in the repo to play with.

```bash
terraform -chdir=modules/naming apply -auto-approve \
  -var workload=payments -var environment=dev -var location=westeurope
```

You should see:

```
suffix = "payments-dev-weu-001"
region_short = "weu"
tags = { ... }
```

and `Apply complete! Resources: 0 added, 0 changed, 0 destroyed.`

**Concept:** an `apply` that creates nothing is completely normal. Terraform applied a
*computation*. Notice `westeurope` became `weu` — that's the module deriving a short
code so every resource name stays consistent.

**Now try:** change `-var environment=dev` to `uat`, or the location to
`northeurope`. Watch every name change together. That is why nothing in this repo
hand-writes a resource name.

Clean up when you're done: `rm modules/naming/terraform.tfstate`

---

## Lesson 3 — The console: a calculator for infrastructure

This is the most useful thing you'll learn all week, and almost nobody knows it exists.

```bash
terraform -chdir=modules/naming console \
  -var workload=shop -var environment=uat -var location=northeurope
```

At the `>` prompt, try these one at a time:

```hcl
local.names["kubernetes_cluster"]
local.suffix
length(local.names)
cidrsubnet("10.60.0.0/16", 6, 1)
upper("dev")
[for x in ["a", "b"] : upper(x)]
```

`local.names` has 57 entries. `cidrsubnet("10.60.0.0/16", 6, 1)` returns
`"10.60.4.0/22"` — that's the exact function this repo uses to carve subnets out of
your address space.

Type `exit` to leave.

**Concept:** when you don't understand an expression in someone's Terraform, paste it
into the console instead of guessing. It evaluates instantly against real values.

---

## Lesson 4 — Read a plan properly

You can't plan against Azure yet, so learn the symbols. Every plan uses these:

```
  + azurerm_redis_cache.this          create
  - azurerm_redis_cache.this          destroy
  ~ azurerm_redis_cache.this          update in place, no downtime
-/+ azurerm_redis_cache.this          DESTROY AND RECREATE
```

`-/+` is the one that matters. It means the resource is deleted and rebuilt — new IP,
empty cache, dropped database. Terraform always tells you why, on the line marked:

```
  ~ sku_name = "Basic" -> "Premium" # forces replacement
```

**The rule:** before any apply, search the plan for `forces replacement` and
`will be destroyed`. If either appears and you didn't expect it, stop.

The last line summarises:

```
Plan: 3 to add, 1 to change, 0 to destroy.
```

A plan with `0 to destroy` is almost always safe. Anything else, read it fully.

---

## Lesson 5 — Break something, and learn what each check actually catches

Feed the naming module a deliberately wrong environment:

```bash
terraform -chdir=modules/naming apply -auto-approve \
  -var workload=payments -var environment=Production-East -var location=westeurope
```

It refuses:

```
Error: Invalid value for variable
  var.environment is "Production-East"
environment must be 2-8 lowercase alphanumeric characters.
```

That's a `validation` block in `modules/naming/variables.tf`. Uppercase and dashes
would break the compacted name forms like `stpaymentsdevweu001`, so the module rejects
them up front rather than failing later at apply.

Now the important part — **the four checks catch different things, and it's worth
knowing which is which**:

| | Catches | Offline? |
|---|---|---|
| `fmt` | formatting only | yes |
| `validate` | syntax, misspelled arguments, type errors | yes |
| `test` | module *logic* — does it produce the right names | yes |
| `plan` | what will actually change in your subscription | **no** |

The trap: **`validate` does not read your `.tfvars` at all.** Put
`environment = "Production-East"` in `envs/dev/terraform.tfvars` and `validate` still
passes, because it checks the configuration's shape, not your values. Values are only
checked once something supplies them — which is what you just saw, and what happens at
`plan`.

Try it if you want to see it for yourself: edit `envs/dev/terraform.tfvars`, run
`terraform -chdir=envs/dev validate`, watch it pass, then put it back with
`git checkout envs/dev/terraform.tfvars`.

**Concept:** free checks catch structure, not intent. `plan` is the only thing that
tells you the truth about your subscription, and it is the one you must actually read.

Run the module's own tests to see logic-level checking:

```bash
terraform -chdir=modules/naming test
```

16 tests, all offline. They cover the Azure naming rules — 24-character Key Vault
truncation, lowercase-only storage accounts — the things that would otherwise fail
halfway through a real apply.

---

## Lesson 6 — Make a real change (still offline)

Add Redis to dev. Open `envs/dev/terraform.tfvars` and find `data_enabled = false`.
Change it to:

```hcl
data_enabled = true
data = {
  redis_enabled  = true
  redis_sku_name = "Basic"
  redis_capacity = 0
}
```

Then:

```bash
terraform fmt -recursive .
terraform -chdir=envs/dev validate
git diff envs/dev/terraform.tfvars
```

Four lines changed, and it validates. No HCL written, no module wired.

**Concept:** this is the whole workflow. Everything in `envs/<env>/terraform.tfvars`
is a switch. The modules and stacks exist so your daily work is editing this one file.

Revert it with `git checkout envs/dev/terraform.tfvars` — or keep it, and it becomes
your first real deploy in Lesson 7.

**Now try:** find `docs/CATALOG.md`, look up another service, and turn it on the same
way. Then turn it off and confirm the diff goes away.

---

## Lesson 7 — Your first real deploy (needs Azure)

Only from here do you need a subscription. Use a personal or sandbox one if you can —
learning on someone's real estate is stressful and unnecessary.

```powershell
az login
./bootstrap/scripts/bootstrap-backend.ps1 -Location westeurope
```

Edit `envs/dev/terraform.tfvars`: set `subscription_id`, and change `workload` to
something of your own.

```powershell
./scripts/tf.ps1 -Env dev -Action init
./scripts/tf.ps1 -Env dev -Action plan
```

**Read the plan.** Roughly 20 resources: a resource group, Log Analytics, Key Vault, a
VNet with seven subnets and their NSGs, a storage account. Find each one and satisfy
yourself you know why it's there.

```powershell
./scripts/tf.ps1 -Env dev -Action apply
```

Then look at it in the portal, and:

```powershell
./scripts/tf.ps1 -Env dev -Action plan
```

The second plan should say **no changes**. That's the property that makes Terraform
worth using: it converges. Running it again does nothing.

---

## Lesson 8 — Drift, the thing that actually bites

With dev deployed, go into the Azure portal and change something by hand. Add a tag to
the resource group. Then:

```powershell
terraform -chdir=envs/dev plan -refresh-only
```

Terraform notices. Now:

```powershell
./scripts/tf.ps1 -Env dev -Action plan
```

It wants to remove your tag — because the code doesn't have it, and the code wins.

**Concept:** this is the single most important thing to understand about Terraform in a
team. Anything you change in the portal gets reverted by the next apply. When you
inherit an estate, that's the risk: somebody fixed something manually during an
incident, never told anyone, and your first apply undoes it.

That's exactly what `terraform plan -refresh-only` is for, and why
[docs/INHERITING.md](docs/INHERITING.md) tells you to run it before touching anything.

Tear down when you're finished:

```powershell
./scripts/tf.ps1 -Env dev -Action destroy
```

---

## What to learn next, in order of usefulness

1. **State.** What it is, why it's precious, why two people applying at once is bad.
   `terraform state list`, `terraform show`.
2. **Modules.** Open `modules/redis/` and read all four files. It's ~200 lines and it's
   the pattern every other module follows.
3. **`for_each` vs `count`.** Why this repo prefers `for_each` — with `count`,
   removing the second item in a list renumbers and recreates everything after it.
4. **Private endpoints and DNS.** The most confusing part of Azure networking.
   `docs/private-endpoints.md`.
5. **Workload identity.** How a pod gets an Azure token without a secret.
   `stacks/aks-platform/main.tf` has the explanation at the top.

---

## When you're stuck

- The error is probably in `docs/troubleshooting.md`
- If it's about an argument: `python scripts/azurerm-schema.py type <resource> <arg>`
- If it's about where something lives: `docs/CATALOG.md`
- If it's mid-task and urgent: [CHEATSHEET.md](CHEATSHEET.md)

Nothing here applies anything until you type `apply`. You can always plan, read, get
confused, and walk away.
