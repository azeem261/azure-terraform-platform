<#
.SYNOPSIS
    Creates a new environment root by cloning an existing one.

.DESCRIPTION
    Environment roots in this repo are deliberately identical except for
    terraform.tfvars, backend.hcl, and the prod provider features block. Copying by
    hand is how they drift apart, so this does it mechanically.

    It clones main.tf, variables.tf, variables-addons.tf, outputs.tf and versions.tf
    verbatim from the source environment, then writes a fresh backend.hcl and a
    terraform.tfvars seeded from the source with the environment name substituted.

    After running it you still need to:
      - set subscription_id in the new terraform.tfvars
      - pick a non-overlapping address_space
      - review the sizing (a UAT environment should usually mirror prod, not dev)

.PARAMETER Name
    Environment name, e.g. qa, staging, uat. Lowercase alphanumeric, 2-8 characters.
    It must also appear in the naming module's allowed_environments list, which by
    default already covers dev, qa, test, stg, staging, uat, preprod, prod, sbx and dr.

.PARAMETER From
    Environment to clone. Default dev. Clone from prod when creating UAT or preprod,
    so you inherit the protective settings rather than dev's permissive ones.

.PARAMETER AddressSpace
    VNet CIDR for the new environment. Must not overlap any other environment.

.PARAMETER StateKey
    Backend state key. Defaults to <workload>/<name>.tfstate taken from the source.

.EXAMPLE
    ./scripts/new-environment.ps1 -Name qa -AddressSpace 10.40.0.0/16

.EXAMPLE
    ./scripts/new-environment.ps1 -Name uat -From prod -AddressSpace 10.50.0.0/16
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true)][string]$Name,
    [string]$From = 'dev',
    [string]$AddressSpace,
    [string]$StateKey
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..')
$sourceDir = Join-Path $repoRoot "envs/$From"
$targetDir = Join-Path $repoRoot "envs/$Name"

function Write-Step { param([string]$M) Write-Host "==> $M" -ForegroundColor Cyan }
function Write-Ok { param([string]$M) Write-Host "    $M" -ForegroundColor Green }
function Write-Warn { param([string]$M) Write-Host "    $M" -ForegroundColor Yellow }

if ($Name -notmatch '^[a-z0-9]{2,8}$') {
    throw "Environment name '$Name' is invalid: use 2-8 lowercase alphanumeric characters."
}
if (-not (Test-Path $sourceDir)) { throw "Source environment not found: envs/$From" }
if (Test-Path $targetDir) { throw "envs/$Name already exists. Delete it first if you mean to recreate it." }

Write-Step "Creating envs/$Name from envs/$From"

if ($PSCmdlet.ShouldProcess($targetDir, 'Create environment directory')) {
    New-Item -ItemType Directory -Path $targetDir | Out-Null
}

# --- shared files, copied verbatim -------------------------------------------
# These four MUST stay byte-identical across environments. /az-verify checks it.

foreach ($file in @('main.tf', 'variables.tf', 'variables-addons.tf', 'outputs.tf')) {
    $src = Join-Path $sourceDir $file
    if (-not (Test-Path $src)) { throw "Missing $file in envs/$From" }
    if ($PSCmdlet.ShouldProcess($file, 'Copy')) {
        Copy-Item $src (Join-Path $targetDir $file)
    }
    Write-Ok "copied $file"
}

# versions.tf is copied too, but prod's differs deliberately (purge_soft_delete_on_destroy).
if ($PSCmdlet.ShouldProcess('versions.tf', 'Copy')) {
    Copy-Item (Join-Path $sourceDir 'versions.tf') (Join-Path $targetDir 'versions.tf')
}
Write-Ok "copied versions.tf (from $From)"

# --- backend.hcl -------------------------------------------------------------

$sourceBackend = Get-Content (Join-Path $sourceDir 'backend.hcl') -Raw
$workload = 'workload'
if ($sourceBackend -match 'key\s*=\s*"([^/]+)/') { $workload = $Matches[1] }
if (-not $StateKey) { $StateKey = "$workload/$Name.tfstate" }

# Keep prod-tier state in its own container; everything else shares the default one.
$container = if ($Name -in @('prod', 'preprod')) { 'tfstate-prod' } else { 'tfstate' }

$backend = $sourceBackend `
    -replace 'key\s*=\s*"[^"]*"', "key                  = `"$StateKey`"" `
    -replace 'container_name\s*=\s*"[^"]*"', "container_name       = `"$container`""
$backend = "# Backend configuration for the $Name environment.`n" +
($backend -split "`n" | Select-Object -Skip 1) -join "`n"

if ($PSCmdlet.ShouldProcess('backend.hcl', 'Write')) {
    Set-Content -Path (Join-Path $targetDir 'backend.hcl') -Value $backend -Encoding utf8 -NoNewline
}
Write-Ok "wrote backend.hcl (key: $StateKey, container: $container)"

# --- terraform.tfvars --------------------------------------------------------

$tfvars = Get-Content (Join-Path $sourceDir 'terraform.tfvars') -Raw
$tfvars = $tfvars -replace 'environment\s*=\s*"[^"]*"', "environment = `"$Name`""

if ($AddressSpace) {
    $tfvars = $tfvars -replace 'address_space\s*=\s*\[[^\]]*\]', "address_space = [`"$AddressSpace`"]"
}

$header = @"
# $($Name.ToUpper()) environment.
#
# Cloned from $From. Before the first apply, set:
#   - subscription_id      (still the placeholder unless you already changed it)
#   - address_space        (must not overlap any other environment)
#   - sizing               (a UAT or staging environment should mirror prod, not dev)
#
# Apply with:  ./scripts/tf.ps1 -Env $Name -Action plan

"@
# Drop the source file's own header comment block.
$body = ($tfvars -split "`n" | Select-Object -Skip 5) -join "`n"
$tfvars = $header + $body

if ($PSCmdlet.ShouldProcess('terraform.tfvars', 'Write')) {
    Set-Content -Path (Join-Path $targetDir 'terraform.tfvars') -Value $tfvars -Encoding utf8 -NoNewline
}
Write-Ok "wrote terraform.tfvars"

# --- report ------------------------------------------------------------------

Write-Host ''
Write-Step "envs/$Name created"
Write-Host ''
Write-Host 'Next:' -ForegroundColor Cyan
Write-Host "  1. Edit envs/$Name/terraform.tfvars"
Write-Host '       subscription_id, address_space, sizing'
if (-not $AddressSpace) {
    Write-Warn "     No -AddressSpace given: it still has $From's range, which WILL overlap."
}
Write-Host "  2. Confirm envs/$Name/backend.hcl points at your state account"
Write-Host "  3. terraform -chdir=envs/$Name init -backend-config=backend.hcl"
Write-Host "  4. ./scripts/tf.ps1 -Env $Name -Action plan"
Write-Host ''
Write-Host 'Then wire it into CI:' -ForegroundColor Cyan
Write-Host "  - pipelines/azure-pipelines.yml: add a stage for $Name"
Write-Host "  - Azure DevOps: create an Environment named $Name, with approvals if it is a"
Write-Host '    gated tier (uat, preprod, prod)'
Write-Host ''
Write-Ok 'The tf wrapper discovers environments automatically, so no edit is needed there.'
Write-Host ''
