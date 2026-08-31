---
name: az-inherit
description: Review a Terraform repository and Azure estate somebody else built, before you change anything. Reports how state is managed, what is not under Terraform, what will surprise you on first apply, and what to extract from the outgoing engineer. Read-only. Use when taking over an existing project or during a handover.
---

# Review inherited Terraform

The goal is **no surprises on your first apply**, not a code review. Be blunt about
risk and skip style opinions entirely — you are assessing what will bite, not what you
would have written differently.

Argument: path to their repo. Default to the current directory.

/ Never run `apply`, `destroy`, `import`, or `state rm` during this review. Plan and
read only.

## 1. Map the repo

```bash
find . -name "*.tf" -not -path '*/.terraform/*' | head -50
find . -name "backend*.tf*" -o -name "*.tfbackend" -o -name "terraform.tfvars" | grep -v '.terraform/'
find . -name ".terraform.lock.hcl" -not -path '*/.terraform/*'
```

Work out: how many root modules (state files) there are, how environments are
separated (directories, workspaces, or tfvars), and whether modules are local,
registry, or from another repo you may not have access to.

Terraform *workspaces* are worth flagging: they share one backend key, so a
`workspace select` mistake applies dev config to prod. This repo uses directories per
environment instead, deliberately.

## 2. State health — the part that can ruin a week

```bash
grep -rn "backend \"" --include="*.tf" . | grep -v '.terraform/'
```

| Finding | Severity | Why |
|---|---|---|
| No backend block (local state) | **Critical** | State lives on somebody's laptop. If it is only there, it is one disk failure from an unmanageable estate. |
| Backend without state locking | **High** | Two concurrent applies corrupt state. |
| `access_key` or `sas_token` in the backend | **High** | A committed storage key. Should be `use_azuread_auth = true`. |
| Providers unpinned (`>=` with no ceiling, or no `required_providers`) | **High** | Your first `init` silently upgrades and produces a huge unexplained diff. |
| No `.terraform.lock.hcl` committed | Medium | Everyone resolves different provider versions. |

Then confirm you can actually reach the state:

```bash
terraform init -backend-config=<their backend file>
terraform state list | wc -l
```

If this fails on auth, stop and fix access **while the outgoing engineer is still
available**. It is the one blocker they cannot help with after they leave.

## 3. Does reality match the code?

Run both, per environment. They answer different questions:

```bash
terraform plan -refresh-only   # has Azure changed underneath state?
terraform plan                 # is the committed code ahead of what is deployed?
```

| refresh-only | plan | Verdict |
|---|---|---|
| clean | clean | Healthy |
| clean | changes | Merged but never deployed. Ask whether that was deliberate. |
| **drift** | clean | **Manual changes in Azure. The next apply reverts them.** |
| drift | changes | Both. Untangle before touching anything. |

Row three is the one to lead your report with. Name the specific resources and say
plainly: applying will undo these.

## 4. Hidden and dangerous constructs

```bash
grep -rn "local-exec\|remote-exec\|null_resource\|terraform_data" --include="*.tf" . | grep -v '.terraform/'
grep -rn "prevent_destroy\|ignore_changes\|lifecycle" --include="*.tf" . | grep -v '.terraform/'
grep -rn "count\|for_each" --include="*.tf" . | grep -c ""
```

- **Provisioners** are imperative steps that do not appear in a plan. They are the most
  common source of "it worked for him".
- **`prevent_destroy`** marks what they were frightened of losing. Take the hint.
- **`ignore_changes`** tells you what another system owns. Removing one starts a fight
  between Terraform and that system.
- **`count` on a resource list** means inserting an item renumbers and recreates
  everything after it. Flag any `count` over a list that is likely to change.

## 5. Secrets

```bash
grep -rniE '(password|secret|api[_-]?key|connection[_-]?string)\s*=\s*"[^"$]' --include="*.tf" --include="*.tfvars" . | grep -v '.terraform/'
git log -p --all -S 'password' -- '*.tf' '*.tfvars' 2>/dev/null | head -40
```

Treat anything found in git history as compromised even if since removed — the history
is the leak. Report it, name the file, and recommend rotation. Do not print the value
itself in your report.

Also check for `*.tfstate` committed to git. State contains every secret in plaintext.

## 6. Blast radius

```bash
terraform state list | wc -l
```

One state file holding hundreds of resources means every change risks everything and
every apply is slow. Note it as a structural risk, but **do not recommend splitting
state during a handover** — that is a project, not a first task.

## 7. What is in Azure but not in Terraform

```bash
python scripts/discover-azure.py --subscription <id> --output inherited-estate.md
terraform state list > managed.txt
```

Compare. Anything in Azure and absent from state is click-ops, another repo, or
abandoned. This is the gap that produces surprises, so quantify it: "N of M resources
are unmanaged".

## Report

Structure it as:

1. **Can I deploy safely today?** One paragraph, direct. This is the only part some
   people will read.
2. **Blockers** — things that stop you deploying at all (state access, expiring
   credentials).
3. **Surprises waiting** — drift, unapplied changes, provisioners, unpinned providers.
   For each: what happens, and when it will bite.
4. **Unmanaged resources** — the count and the notable ones.
5. **Ask the outgoing engineer** — a specific numbered list drawn from what you found,
   not generic questions. If you spotted an `ignore_changes` on an odd attribute, ask
   about *that*. Cross-reference [docs/INHERITING.md](../../../docs/INHERITING.md).
6. **Leave alone for now** — things that look wrong but are load-bearing or risky to
   touch during a handover.

Rank everything by what breaks first, not by what is easiest to fix. Say plainly when
something is fine: a clean inherited estate is a real result, and padding the report
with style nitpicks buries the findings that matter.
