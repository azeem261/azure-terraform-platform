<#
.SYNOPSIS
    Creates the Azure Storage backend that holds Terraform state.

.DESCRIPTION
    This is the one thing that cannot be managed by the Terraform it stores state for,
    so it is a script you run once per subscription (or once per estate) before any
    terraform init.

    What it creates:
      - a resource group for shared state
      - a storage account with versioning, soft delete, blob-public-access off,
        a TLS 1.2 floor, and shared key auth DISABLED (Entra ID only)
      - a container per environment tier
      - a Storage Blob Data Contributor grant for whoever runs this
      - a management lock on the resource group, because losing state is the one
        mistake with no clean recovery

    Shared key auth is off deliberately. Terraform then authenticates to state with
    your Entra ID identity via use_azuread_auth = true in backend.hcl, so there is no
    storage key to leak, store, or rotate.

.PARAMETER SubscriptionId
    Target subscription. Defaults to the current az CLI subscription.

.PARAMETER ResourceGroupName
    Resource group for the state account.

.PARAMETER StorageAccountName
    Globally unique, 3-24 lowercase alphanumeric characters. Omit to have one
    generated with a random suffix.

.PARAMETER Location
    Azure region for the state account.

.PARAMETER Containers
    Containers to create. One per isolation boundary; prod is kept separate so a
    lower-environment mistake cannot reach prod state.

.PARAMETER GrantPrincipalIds
    Extra principals (your platform team group, your pipeline identity) to grant
    Storage Blob Data Contributor on the account.

.PARAMETER WhatIf
    Show what would happen without creating anything.

.EXAMPLE
    ./bootstrap-backend.ps1 -Location westeurope

.EXAMPLE
    ./bootstrap-backend.ps1 -Location westeurope -StorageAccountName sttfstatepay001 -GrantPrincipalIds @('<pipeline-sp-object-id>')
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [string]$SubscriptionId,
    [string]$ResourceGroupName = 'rg-tfstate-shared',
    [string]$StorageAccountName,
    [Parameter(Mandatory = $true)][string]$Location,
    [string[]]$Containers = @('tfstate', 'tfstate-prod'),
    [string[]]$GrantPrincipalIds = @(),
    [switch]$SkipResourceGroupLock
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Write-Step { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok { param([string]$Message) Write-Host "    $Message" -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host "    $Message" -ForegroundColor Yellow }

# --- preflight ---------------------------------------------------------------

if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    throw 'Azure CLI (az) not found on PATH. Install it and run az login first.'
}

$account = az account show 2>$null | ConvertFrom-Json
if (-not $account) {
    throw 'Not signed in to Azure. Run: az login'
}

if ($SubscriptionId) {
    Write-Step "Selecting subscription $SubscriptionId"
    az account set --subscription $SubscriptionId | Out-Null
    $account = az account show | ConvertFrom-Json
}

$SubscriptionId = $account.id
$signedInObjectId = (az ad signed-in-user show --query id -o tsv 2>$null)

Write-Step 'Context'
Write-Ok "Subscription : $($account.name) ($SubscriptionId)"
Write-Ok "Tenant       : $($account.tenantId)"
Write-Ok "Identity     : $($account.user.name)"

if (-not $StorageAccountName) {
    # Storage account names are global, so a random suffix avoids collisions.
    $suffix = -join ((48..57) + (97..122) | Get-Random -Count 6 | ForEach-Object { [char]$_ })
    $StorageAccountName = "sttfstate$suffix"
    Write-Warn "No -StorageAccountName given; generated: $StorageAccountName"
}

if ($StorageAccountName -notmatch '^[a-z0-9]{3,24}$') {
    throw "StorageAccountName '$StorageAccountName' is invalid: it must be 3-24 lowercase alphanumeric characters."
}

# --- resource group ----------------------------------------------------------

Write-Step "Resource group $ResourceGroupName"
$rgExists = (az group exists --name $ResourceGroupName) -eq 'true'

if ($rgExists) {
    Write-Ok 'Already exists; leaving as is.'
}
elseif ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create resource group')) {
    az group create `
        --name $ResourceGroupName `
        --location $Location `
        --tags purpose=terraform-state managedBy=bootstrap-script criticality=high `
        --output none
    Write-Ok 'Created.'
}

# --- storage account ---------------------------------------------------------

Write-Step "Storage account $StorageAccountName"
$saExists = az storage account show --name $StorageAccountName --resource-group $ResourceGroupName 2>$null

if ($saExists) {
    Write-Ok 'Already exists; leaving as is.'
}
elseif ($PSCmdlet.ShouldProcess($StorageAccountName, 'Create storage account')) {
    # Note: shared key access is disabled. Everything below authenticates with Entra ID.
    az storage account create `
        --name $StorageAccountName `
        --resource-group $ResourceGroupName `
        --location $Location `
        --sku Standard_ZRS `
        --kind StorageV2 `
        --min-tls-version TLS1_2 `
        --allow-blob-public-access false `
        --allow-shared-key-access false `
        --https-only true `
        --tags purpose=terraform-state managedBy=bootstrap-script criticality=high `
        --output none
    Write-Ok 'Created (ZRS, TLS 1.2 floor, no public access, shared keys disabled).'

    Write-Step 'Enabling blob versioning and soft delete'
    az storage account blob-service-properties update `
        --account-name $StorageAccountName `
        --resource-group $ResourceGroupName `
        --enable-versioning true `
        --enable-delete-retention true `
        --delete-retention-days 30 `
        --enable-container-delete-retention true `
        --container-delete-retention-days 30 `
        --output none
    Write-Ok 'Versioning on, 30-day soft delete on blobs and containers.'
}

$storageAccountId = az storage account show `
    --name $StorageAccountName `
    --resource-group $ResourceGroupName `
    --query id -o tsv

# --- RBAC --------------------------------------------------------------------
# Grant data-plane access BEFORE creating containers: with shared keys disabled,
# container creation itself goes through Entra ID and needs this role.

Write-Step 'Granting Storage Blob Data Contributor'
$principals = @()
if ($signedInObjectId) { $principals += $signedInObjectId }
$principals += $GrantPrincipalIds
$principals = $principals | Where-Object { $_ } | Select-Object -Unique

foreach ($principalId in $principals) {
    $existing = az role assignment list `
        --assignee $principalId `
        --role 'Storage Blob Data Contributor' `
        --scope $storageAccountId `
        --query "[0].id" -o tsv 2>$null

    if ($existing) {
        Write-Ok "$principalId already has the role."
    }
    elseif ($PSCmdlet.ShouldProcess($principalId, 'Grant Storage Blob Data Contributor')) {
        az role assignment create `
            --assignee-object-id $principalId `
            --assignee-principal-type ServicePrincipal `
            --role 'Storage Blob Data Contributor' `
            --scope $storageAccountId `
            --output none 2>$null

        if ($LASTEXITCODE -ne 0) {
            # Fall back for user principals, where the type above is wrong.
            az role assignment create `
                --assignee $principalId `
                --role 'Storage Blob Data Contributor' `
                --scope $storageAccountId `
                --output none
        }
        Write-Ok "Granted to $principalId."
    }
}

# Role assignments are eventually consistent; the container calls below will 403 if
# we race them.
Write-Warn 'Waiting 30s for RBAC propagation before touching the data plane...'
Start-Sleep -Seconds 30

# --- containers --------------------------------------------------------------

foreach ($container in $Containers) {
    Write-Step "Container $container"
    if ($PSCmdlet.ShouldProcess($container, 'Create blob container')) {
        $exists = az storage container exists `
            --name $container `
            --account-name $StorageAccountName `
            --auth-mode login `
            --query exists -o tsv 2>$null

        if ($exists -eq 'true') {
            Write-Ok 'Already exists.'
        }
        else {
            az storage container create `
                --name $container `
                --account-name $StorageAccountName `
                --auth-mode login `
                --output none
            Write-Ok 'Created.'
        }
    }
}

# --- lock --------------------------------------------------------------------

if (-not $SkipResourceGroupLock) {
    Write-Step 'Locking the state resource group'
    $lockExists = az lock list --resource-group $ResourceGroupName --query "[?name=='tfstate-donotdelete'].id" -o tsv 2>$null
    if ($lockExists) {
        Write-Ok 'Lock already present.'
    }
    elseif ($PSCmdlet.ShouldProcess($ResourceGroupName, 'Create CanNotDelete lock')) {
        az lock create `
            --name tfstate-donotdelete `
            --resource-group $ResourceGroupName `
            --lock-type CanNotDelete `
            --notes 'Terraform state. Deleting this is unrecoverable. Remove the lock deliberately.' `
            --output none
        Write-Ok 'CanNotDelete lock created.'
    }
}

# --- output ------------------------------------------------------------------

Write-Host ''
Write-Host 'Backend is ready. Put these values in each envs/<env>/backend.hcl:' -ForegroundColor Cyan
Write-Host ''
Write-Host "resource_group_name  = `"$ResourceGroupName`""
Write-Host "storage_account_name = `"$StorageAccountName`""
Write-Host "container_name       = `"$($Containers[0])`""
Write-Host "key                  = `"<workload>/<env>.tfstate`""
Write-Host 'use_azuread_auth     = true'
Write-Host ''
Write-Host 'Then, from an env directory:' -ForegroundColor Cyan
Write-Host '  terraform init -backend-config=backend.hcl'
Write-Host ''

# Offer to write the values straight into the env files.
$repoRoot = Resolve-Path (Join-Path $PSScriptRoot '..' '..')
$envDirs = Get-ChildItem -Path (Join-Path $repoRoot 'envs') -Directory -ErrorAction SilentlyContinue

foreach ($envDir in $envDirs) {
    $backendFile = Join-Path $envDir.FullName 'backend.hcl'
    if (-not (Test-Path $backendFile)) { continue }

    $content = Get-Content $backendFile -Raw
    if ($content -notmatch 'REPLACE_WITH_STATE_ACCOUNT') { continue }

    if ($PSCmdlet.ShouldProcess($backendFile, 'Write storage account name')) {
        $content = $content -replace 'REPLACE_WITH_STATE_ACCOUNT', $StorageAccountName
        $content = $content -replace 'resource_group_name  = "[^"]*"', "resource_group_name  = `"$ResourceGroupName`""
        Set-Content -Path $backendFile -Value $content -Encoding utf8 -NoNewline
        Write-Ok "Updated $backendFile"
    }
}
