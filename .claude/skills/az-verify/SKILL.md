---
name: az-verify
description: Format, validate and lint every module, stack and environment in this Terraform repo. Use after any change to HCL, and before committing or opening a PR. Requires no Azure credentials.
---

# Verify the whole repo

Run the full static check sweep and report precisely what passed and what failed.
This needs no Azure credentials, so it always works.

## Steps

1. **Format**

   ```bash
   terraform fmt -recursive .
   ```

   Report which files it rewrote. If none, say so.

2. **Validate every directory.** Run this from the repo root:

   ```bash
   for d in modules/*/ stacks/*/ envs/*/; do
     [ -f "${d}versions.tf" ] || continue
     terraform -chdir="$d" init -backend=false -no-color >/dev/null 2>&1
     out=$(terraform -chdir="$d" validate -no-color 2>&1)
     if echo "$out" | grep -q Success; then
       printf "  OK    %s\n" "$d"
     else
       printf "  FAIL  %s\n" "$d"
       echo "$out" | head -20
     fi
   done
   ```

   `init -backend=false` is what allows this unauthenticated. Do not drop it.

3. **Provider declarations match usage.** A module must declare exactly the providers
   it uses — no more (tflint flags unused ones), no fewer (init fails):

   Only `modules/` is checked. Stacks and env roots legitimately declare `azurerm`
   with no direct resources of their own, to consolidate the version constraint.

   ```bash
   python - <<'PY'
   import glob, os, re
   for d in sorted(glob.glob("modules/*/")):
       vf = os.path.join(d, "versions.tf")
       declared = set(re.findall(r'^\s{4}(\w+) = \{', open(vf).read(), re.M)) if os.path.exists(vf) else set()
       body = "".join(open(f, encoding="utf-8").read()
                      for f in glob.glob(os.path.join(d, "*.tf")) if not f.endswith("versions.tf"))
       used = {p for p in ("random","tls","time","azuread","azurerm")
               if re.search(r'(resource|data)\s+"' + p + r'_', body)}
       for p in sorted(declared - used): print(f"  UNUSED   {d}: {p}")
       for p in sorted(used - declared): print(f"  MISSING  {d}: {p}")
   PY
   ```

4. **Run module tests.** These use `command = plan`, so they need no Azure credentials:

   ```bash
   for dir in modules/*/ stacks/*/; do
     ls "${dir}"tests/*.tftest.hcl >/dev/null 2>&1 || continue
     echo "--- ${dir}"
     terraform -chdir="${dir}" test -no-color
   done
   ```

5. **Module docs are current.** READMEs are generated from the HCL, so a stale one
   means the documentation now contradicts the code:

   ```bash
   python scripts/gen-module-docs.py --check
   ```

6. **tflint**, only if it is installed (`command -v tflint`). If it is missing, say so
   and move on rather than trying to install it.

   ```bash
   tflint --init && tflint --recursive --format compact
   ```

7. **Env roots stay in sync.** `envs/dev`, `envs/test` and `envs/prod` must have
   identical `main.tf`, `variables.tf`, `variables-addons.tf` and `outputs.tf`:

   ```bash
   for f in main.tf variables.tf variables-addons.tf outputs.tf; do
     for e in test prod; do
       diff -q "envs/dev/$f" "envs/$e/$f" >/dev/null 2>&1 || echo "  DIFFERS: envs/$e/$f vs envs/dev/$f"
     done
   done
   ```

   Only `terraform.tfvars`, `backend.hcl` and the prod provider `features` block are
   meant to differ. A difference in the four files above is a bug unless it was
   deliberate — if it was, apply it to all three.

## Reporting

Give a short summary: counts of OK/FAIL, then the details of any failure with the
file and line. For each failure, look up the real schema before proposing a fix:

```bash
python scripts/azurerm-schema.py grep <resource> <attribute-fragment>
python scripts/azurerm-schema.py type <resource> <attribute>
```

Do not report success unless every step actually passed.
