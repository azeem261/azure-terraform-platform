<#
.SYNOPSIS
    Wrapper for running Terraform against an environment in this repo.

.DESCRIPTION
    Removes the three things that go wrong when running Terraform by hand:

      1. Applying to the wrong environment. This script always requires -Env, prints
         the subscription it resolved, and asks for confirmation before touching
         anything other than dev.
      2. Forgetting -backend-config, which silently creates local state.
      3. Forgetting -var-file, which then applies with defaults.

    It also refuses to run destroy against prod without an explicit override, and
    checks that your az login subscription matches the one in the environment's
    tfvars before doing anything.

.PARAMETER Env
    Environment directory under envs/: dev, test, or prod.

.PARAMETER Action
    init, plan, apply, destroy, output, fmt, validate, show, refresh, unlock, or console.

.PARAMETER AutoApprove
    Skip the interactive confirmation. Intended for automation; prefer the pipeline.

.PARAMETER Target
    Pass through -target. Use sparingly: targeted applies leave state and config out
    of step, and the drift shows up later as a surprise.

.PARAMETER LockId
    Lock ID for -Action unlock, taken from the error message Terraform printed.

.PARAMETER ExtraArgs
    Anything else to pass straight to Terraform.

.EXAMPLE
    ./scripts/tf.ps1 -Env dev -Action init

.EXAMPLE
    ./scripts/tf.ps1 -Env dev -Action plan

.EXAMPLE
    ./scripts/tf.ps1 -Env prod -Action apply

.EXAMPLE
    ./scripts/tf.ps1 -Env dev -Action output -ExtraArgs '-json'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [ValidateSet('dev', 'test', 'prod')]
    [string]$Env,

    [Parameter(Mandatory = $true)]
    [ValidateSet('init', 'plan', 'apply', 'destroy', 'output', 'fmt', 'validate', 'show', 'refresh', 'unlock', 'console')]
    [string]$Action,

    [switch]$AutoApprove,
    [string[]]$Target = @(),
    [string]$LockId,
    [switch]$IReallyMeanIt,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$ExtraArgs = @()
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..')
$envDir = Join-Path $repoRoot "envs/$Env"
$backendFile = Join-Path $envDir 'backend.hcl'
$varFile = Join-Path $envDir 'terraform.tfvars'

function Write-Step { param([string]$M) Write-Host "==> $M" -ForegroundColor Cyan }
function Write-Ok { param([string]$M) Write-Host "    $M" -ForegroundColor Green }
function Write-Warn { param([string]$M) Write-Host "    $M" -ForegroundColor Yellow }
function Write-Err { param([string]$M) Write-Host "    $M" -ForegroundColor Red }

# --- preflight ---------------------------------------------------------------

if (-not (Test-Path $envDir)) { throw "Environment directory not found: $envDir" }
if (-not (Get-Command terraform -ErrorAction SilentlyContinue)) { throw 'terraform not found on PATH.' }

if (-not (Test-Path $backendFile)) {
    Write-Warn "No backend.hcl in $envDir. State will be local, which is fine for a scratch test and wrong for anything else."
}
elseif ((Get-Content $backendFile -Raw) -match 'REPLACE_WITH_STATE_ACCOUNT') {
    throw @"
$backendFile still contains the REPLACE_WITH_STATE_ACCOUNT placeholder.

Create the state backend first:
  ./bootstrap/scripts/bootstrap-backend.ps1 -Location <region>

That script fills these files in for you.
"@
}

# --- subscription guard ------------------------------------------------------
# Comparing the signed-in subscription against the one in tfvars is what stops the
# classic mistake of applying dev config into the prod subscription.

$expectedSubscription = $null
if (Test-Path $varFile) {
    $match = Select-String -Path $varFile -Pattern '^\s*subscription_id\s*=\s*"([^"]+)"' | Select-Object -First 1
    if ($match) { $expectedSubscription = $match.Matches[0].Groups[1].Value }
}

if (Get-Command az -ErrorAction SilentlyContinue) {
    $account = az account show 2>$null | ConvertFrom-Json
    if ($account) {
        Write-Step 'Context'
        Write-Ok "Environment  : $Env"
        Write-Ok "Directory    : envs/$Env"
        Write-Ok "Signed in as : $($account.user.name)"
        Write-Ok "Subscription : $($account.name) ($($account.id))"

        if ($expectedSubscription -and $expectedSubscription -ne '00000000-0000-0000-0000-000000000000') {
            if ($account.id -ne $expectedSubscription) {
                Write-Err "MISMATCH: envs/$Env/terraform.tfvars targets $expectedSubscription"
                Write-Err "but you are signed in to $($account.id)."
                Write-Err ''
                Write-Err "Switch with: az account set --subscription $expectedSubscription"
                throw 'Refusing to continue with a subscription mismatch.'
            }
            Write-Ok 'Subscription matches tfvars.'
        }
        elseif ($expectedSubscription) {
            Write-Warn 'subscription_id in tfvars is still the placeholder. Set it before applying.'
        }
    }
    else {
        Write-Warn 'Not signed in to Azure (az login). Terraform will fail unless credentials come from elsewhere.'
    }
}

# --- guard rails -------------------------------------------------------------

if ($Action -eq 'destroy' -and $Env -eq 'prod' -and -not $IReallyMeanIt) {
    throw @'
Refusing to destroy prod.

If this is genuinely what you want, re-run with -IReallyMeanIt. Note that prod also
has a CanNotDelete lock on its resource group and purge protection on its Key Vault,
so the destroy will still fail until you remove those deliberately. That is by design.
'@
}

# --- build the command -------------------------------------------------------

$tfArgs = @("-chdir=$envDir", $Action)

switch ($Action) {
    'init' {
        if (Test-Path $backendFile) { $tfArgs += "-backend-config=$backendFile" }
        $tfArgs += '-input=false'
        # Reconcile the lock file with whatever the provider constraints now allow.
        $tfArgs += '-upgrade'
    }
    'plan' {
        if (Test-Path $varFile) { $tfArgs += "-var-file=$varFile" }
        $tfArgs += '-input=false'
        $tfArgs += '-lock-timeout=5m'
        $tfArgs += "-out=$envDir/tfplan"
    }
    'apply' {
        # Apply the saved plan when one exists, so what runs is what you reviewed.
        if (Test-Path "$envDir/tfplan") {
            Write-Ok 'Applying the saved plan at tfplan.'
            $tfArgs += 'tfplan'
        }
        else {
            Write-Warn 'No saved plan found; applying from configuration directly.'
            if (Test-Path $varFile) { $tfArgs += "-var-file=$varFile" }
            $tfArgs += '-lock-timeout=5m'
            if ($AutoApprove) { $tfArgs += '-auto-approve' }
        }
        $tfArgs += '-input=false'
    }
    'destroy' {
        if (Test-Path $varFile) { $tfArgs += "-var-file=$varFile" }
        $tfArgs += '-lock-timeout=5m'
        $tfArgs += '-input=false'
        if ($AutoApprove) { $tfArgs += '-auto-approve' }
    }
    'refresh' {
        if (Test-Path $varFile) { $tfArgs += "-var-file=$varFile" }
        $tfArgs += '-input=false'
    }
    'console' {
        if (Test-Path $varFile) { $tfArgs += "-var-file=$varFile" }
    }
    'unlock' {
        if (-not $LockId) { throw 'Pass -LockId <id> from the Terraform error message.' }
        # force-unlock is a two-word command, so rebuild the argument list.
        $tfArgs = @("-chdir=$envDir", 'force-unlock', '-force', $LockId)
    }
    'show' {
        if (Test-Path "$envDir/tfplan") { $tfArgs += 'tfplan' }
    }
    'fmt' {
        $tfArgs = @('fmt', '-recursive', $repoRoot.Path)
    }
}

foreach ($t in $Target) { $tfArgs += "-target=$t" }
if ($Target.Count -gt 0) {
    Write-Warn 'Using -target. This leaves state and configuration out of step; re-run a full plan afterwards.'
}
$tfArgs += $ExtraArgs

# --- confirmation ------------------------------------------------------------

$mutating = $Action -in @('apply', 'destroy')
if ($mutating -and $Env -ne 'dev' -and -not $AutoApprove) {
    Write-Host ''
    Write-Host "About to run '$Action' against $($Env.ToUpper())." -ForegroundColor Yellow
    $confirmation = Read-Host "Type the environment name ($Env) to continue"
    if ($confirmation -ne $Env) {
        Write-Host 'Cancelled.' -ForegroundColor Yellow
        exit 1
    }
}

# --- run ---------------------------------------------------------------------

Write-Step "terraform $($tfArgs -join ' ')"
Write-Host ''

$env:TF_INPUT = '0'

& terraform @tfArgs
$exitCode = $LASTEXITCODE

Write-Host ''
if ($exitCode -ne 0) {
    Write-Err "terraform $Action failed with exit code $exitCode."
    exit $exitCode
}

Write-Ok "terraform $Action completed."

if ($Action -eq 'plan') {
    Write-Host ''
    Write-Host 'Review the plan above, then apply it with:' -ForegroundColor Cyan
    Write-Host "  ./scripts/tf.ps1 -Env $Env -Action apply"
}
