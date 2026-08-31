# Taking over somebody else's Azure Terraform

For when you join a project that already has infrastructure, and the person who built
it is leaving.

The outgoing engineer is a wasting asset. Everything in Part 1 is expensive or
impossible to reconstruct once they are gone; everything in Part 2 you can work out
yourself, slowly. So spend their remaining time on Part 1, and do not let a handover
meeting drift into a code walkthrough — you can read code.

---

## Part 1 — Get this from them before they leave

Ordered by how badly it hurts to lose. Ask for artefacts, not explanations: a
screenshot of the service connection beats a description of it.

### The things that stop you deploying at all

1. **Where is the state, and who can read it?**
   Storage account name, resource group, subscription, container, and the key per
   environment. Then confirm *your* account can actually read it, while they are still
   there to grant it. A backend you cannot authenticate to is a hard stop.

2. **Every pipeline identity, and how it authenticates.**
   Service connection names, the app registration behind each, whether it is workload
   identity federation or a client secret. **If any is a secret, get its expiry date.**
   An expiring secret nobody knows about is the classic three-months-later outage.

3. **What is NOT in Terraform.**
   Ask directly: "what did you create by hand, or fix in the portal and never bring
   back into code?" Everyone has some. This is the single highest-value question in the
   whole handover, and the answer is never "nothing".

4. **Anything manual in a deploy.**
   A script run before apply, a migration triggered by hand, a feature flag toggled in
   the portal, a DNS record updated elsewhere. These are invisible in the repo and will
   bite on your first release.

5. **Break-glass access.**
   How do you get in when Entra ID, the pipeline, or their account is unavailable? Who
   else holds it? Is it documented anywhere you can reach?

### The things that cost you a bad week

6. **Which environments are real, and which are abandoned.**
   You mentioned dev and QA exist with staging, UAT and prod to come. Confirm whether
   QA is genuinely used or a leftover, and whether anything in dev is load-bearing for
   someone else.

7. **Why anything unusual is the way it is.**
   Every estate has a decision that looks wrong and is not: a pinned old version, a
   public endpoint that must stay public, a resource in a strange region, a hardcoded
   IP. Ask "what looks wrong but should not be changed?" Write the answers down —
   they are the reasons your future self will not rediscover.

8. **What has broken before, and how it was fixed.**
   Past incidents predict future ones better than any document.

9. **Quota and limits already hit.**
   Especially AI model capacity per region, public IP counts, and vCPU quota. These
   fail at apply, not plan, so you find out at the worst moment.

10. **Who to call.** Which Azure subscription owner, which internal team owns DNS,
    networking, or the Entra tenant. Org knowledge, not technical.

### Ask for these as files

- Export of the ADO pipeline definitions and variable groups (note which variables are
  secret and where their values live)
- The subscription and resource group list per environment
- Any runbook, however scrappy — a Slack message pasted into a text file counts
- `terraform state list` output per environment, saved to a file

---

## Part 2 — Verify it yourself, do not take answers on trust

Not because they are lying, but because everyone's mental model of their own estate
has gaps. Run these while they are still around to explain surprises.

### What actually exists

```bash
python scripts/discover-azure.py --subscription <id> --output inherited-estate.md
```

Read-only. Inventories the estate, ranks findings by severity, and flags public
exposure, privileged identities, untagged resources and idle spend.

### What Terraform actually manages

Compare the estate against state. Anything in Azure but not in state is either
click-ops or someone else's Terraform:

```bash
# In their repo, per environment
terraform init -backend-config=backend.hcl
terraform state list > managed-<env>.txt
terraform plan -refresh-only     # does state still match reality?
terraform plan                   # is main ahead of what is deployed?
```

Four outcomes, and they mean different things:

| refresh-only | plan | Meaning |
|---|---|---|
| clean | clean | Healthy. Rare and lovely. |
| clean | changes | Somebody merged without deploying. Find out if it was intentional. |
| **drift** | clean | Somebody changed Azure by hand. **The next apply will revert it.** |
| drift | changes | Both. Untangle before you touch anything. |

The third row is the dangerous one. If you apply without understanding it, you silently
undo a fix somebody made during an incident.

### Read their Terraform for risk, not for style

Run `/az-inherit` in their repo, or check by hand:

| Check | Why it matters |
|---|---|
| Is state remote and locked? | Local state, or no locking, means two applies can corrupt it |
| Are providers pinned? | An unpinned provider means your first `init` silently upgrades and produces a huge diff |
| Any secrets committed? | `git log -p \| grep -iE 'password\|secret\|key ='` — assume anything found is compromised |
| Any `prevent_destroy` or locks? | Tells you what they were frightened of |
| `local-exec` / `null_resource`? | Hidden imperative steps that will not be obvious from the plan |
| Hardcoded subscription or tenant IDs | Tells you what will break when you point it elsewhere |
| Modules from a registry or another repo | An external dependency you may not have access to |

---

## Part 3 — Migrating toward this repo

You do not have to choose between their repo and this one on day one, and you should
not. The safe order:

1. **Change nothing for the first week.** Learn what deploys and how.
2. **Adopt their state as-is.** Keep using their repo to deploy while you read it.
3. **Add new things with these modules.** Anything genuinely new — staging, UAT — you
   build here, in its own state file. No migration risk, and you get a working example
   in place alongside theirs to compare.
4. **Move existing workloads only when there is a reason**, one state file at a time.
   `/az-import` and `scripts/import-existing.py` generate the import blocks. Never
   `terraform destroy` something to recreate it under new management.

For the ACA-to-AKS move you mentioned, see
[COOKBOOK: move a workload from Container Apps to AKS](COOKBOOK.md#15-move-a-workload-from-container-apps-to-aks).

---

## Part 4 — First two weeks

**Week 1, read-only.** Get access to everything, including state. Run the discovery
script. Run `terraform plan` in every environment and understand every diff. Sit in on
a deploy rather than doing one. Write down every question the outgoing engineer answers
— that document is worth more than any diagram.

**Week 2, small and reversible.** Make one trivial change and take it through the full
pipeline to prod. A tag, a log retention setting. What you are testing is the process,
not the change: whether approvals work, whether you can roll back, whether anything
manual is hiding in the middle.

Then, and only then, start improving things.

---

## The question worth asking twice

> **"What would break if you were unavailable for a month?"**

Asked early, it gets you a polite answer. Asked again near their last day, when they
are mentally already gone and no longer defending the estate, it gets you the truth.
