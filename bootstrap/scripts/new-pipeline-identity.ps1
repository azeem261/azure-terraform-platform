<#
.SYNOPSIS
    Creates the Entra ID identity your Azure DevOps pipeline uses to deploy.

.DESCRIPTION
    Supports both auth models:

      -AuthMode Oidc    (recommended) Creates an app registration with a federated
                        credential trusting Azure DevOps. No secret exists, so there
                        is nothing to rotate or leak.

      -AuthMode Secret  Creates an app registration with a client secret. Use only
                        where federation is unavailable. The secret is printed once
                        and never retrievable again.

    ---------------------------------------------------------------------------
    OIDC: the order of operations matters
    ---------------------------------------------------------------------------
    Azure DevOps generates the issuer and subject, so you cannot invent them. Either:

    A. Let ADO create everything (simplest): in ADO, Project Settings ->
       Service connections -> New -> Azure Resource Manager -> Workload identity
       federation (automatic). ADO creates the app registration and federation for
       you. Then run this script with -ExistingClientId <the app id ADO created>
       and -SkipAppCreation to add the role assignments.

    B. Manual federation (what this script does by default): in ADO choose
       "Workload identity federation (manual)". ADO shows you an Issuer URL and a
       Subject Identifier. Pass those here as -Issuer and -Subject. Then paste the
       resulting Application (client) ID and Tenant ID back into ADO.

    ---------------------------------------------------------------------------
    Permissions granted
    ---------------------------------------------------------------------------
    Contributor is not sufficient on its own: this configuration creates role
    assignments (AKS to ACR, apps to Key Vault), and creating role assignments
    requires Microsoft.Authorization/roleAssignments/write. That is why
    "Role Based Access Control Administrator" is granted alongside Contributor.

    Prefer Contributor + RBAC Administrator over Owner: Owner also allows granting
    Owner, which is how a pipeline identity quietly becomes a privilege escalation
    path.

.PARAMETER AuthMode
    Oidc or Secret.

.PARAMETER DisplayName
    App registration display name.

.PARAMETER SubscriptionId
    Subscription to scope role assignments to. Defaults to the current one.

.PARAMETER Issuer
    OIDC issuer URL from the Azure DevOps service connection screen.
    Typically https://vstoken.dev.azure.com/<organization-id>.

.PARAMETER Subject
    Subject identifier from the same screen.
    Typically sc://<organization>/<project>/<service-connection-name>.

.PARAMETER ResourceGroupScope
    Scope role assignments to one resource group instead of the whole subscription.
    Tighter, and worth doing once you know which groups the pipeline touches.

.PARAMETER ExistingClientId
    Use an existing app registration rather than creating one.

.PARAMETER SkipAppCreation
    Only add role assignments to -ExistingClientId.

.EXAMPLE
    ./new-pipeline-identity.ps1 -AuthMode Oidc `
        -DisplayName sp-terraform-payments `
        -Issuer 'https://vstoken.dev.azure.com/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee' `
        -Subject 'sc://contoso/payments/azure-prod'

.EXAMPLE
    ./new-pipeline-identity.ps1 -AuthMode Secret -DisplayName sp-terraform-payments
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [ValidateSet('Oidc', 'Secret')][string]$AuthMode = 'Oidc',
    [string]$DisplayName = 'sp-terraform-pipeline',
    [string]$SubscriptionId,
    [string]$Issuer,
    [string]$Subject,
    [string]$ResourceGroupScope,
    [string]$ExistingClientId,
    [switch]$SkipAppCreation,
    [int]$SecretExpiryMonths = 6
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Write-Step { param([string]$Message) Write-Host "==> $Message" -ForegroundColor Cyan }
function Write-Ok { param([string]$Message) Write-Host "    $Message" -ForegroundColor Green }
function Write-Warn { param([string]$Message) Write-Host "    $Message" -ForegroundColor Yellow }

if (-not (Get-Command az -ErrorAction SilentlyContinue)) {
    throw 'Azure CLI (az) not found on PATH. Install it and run az login first.'
}

$account = az account show 2>$null | ConvertFrom-Json
if (-not $account) { throw 'Not signed in to Azure. Run: az login' }

if ($SubscriptionId) {
    az account set --subscription $SubscriptionId | Out-Null
    $account = az account show | ConvertFrom-Json
}
$SubscriptionId = $account.id
$tenantId = $account.tenantId

if ($AuthMode -eq 'Oidc' -and -not $SkipAppCreation) {
    if (-not $Issuer -or -not $Subject) {
        throw @'
OIDC mode needs -Issuer and -Subject.

Get them from Azure DevOps:
  Project Settings -> Service connections -> New service connection
  -> Azure Resource Manager -> Workload identity federation (manual)

The dialog shows an Issuer URL and a Subject Identifier. Pass both here, then paste
the Application (client) ID and Tenant ID this script prints back into that dialog.
'@
    }
}

Write-Step 'Context'
Write-Ok "Subscription : $($account.name) ($SubscriptionId)"
Write-Ok "Tenant       : $tenantId"
Write-Ok "Auth mode    : $AuthMode"

# --- app registration --------------------------------------------------------

$clientId = $ExistingClientId

if (-not $SkipAppCreation) {
    Write-Step "App registration '$DisplayName'"

    $existing = az ad app list --display-name $DisplayName --query "[0].appId" -o tsv 2>$null
    if ($existing) {
        $clientId = $existing
        Write-Ok "Already exists: $clientId"
    }
    elseif ($PSCmdlet.ShouldProcess($DisplayName, 'Create app registration')) {
        $clientId = az ad app create --display-name $DisplayName --query appId -o tsv
        Write-Ok "Created: $clientId"
    }
}

if (-not $clientId) { throw 'No client ID available. Pass -ExistingClientId or allow app creation.' }

# --- service principal -------------------------------------------------------

Write-Step 'Service principal'
$spObjectId = az ad sp list --filter "appId eq '$clientId'" --query "[0].id" -o tsv 2>$null

if ($spObjectId) {
    Write-Ok "Already exists: $spObjectId"
}
elseif ($PSCmdlet.ShouldProcess($clientId, 'Create service principal')) {
    az ad sp create --id $clientId --output none
    # Directory writes are eventually consistent; give replication a moment.
    Start-Sleep -Seconds 10
    $spObjectId = az ad sp list --filter "appId eq '$clientId'" --query "[0].id" -o tsv
    Write-Ok "Created: $spObjectId"
}

# --- credentials -------------------------------------------------------------

$clientSecret = $null

if ($AuthMode -eq 'Oidc') {
    if ($Issuer -and $Subject) {
        Write-Step 'Federated credential'
        $credName = 'azure-devops'
        $appObjectId = az ad app show --id $clientId --query id -o tsv

        $existingCred = az ad app federated-credential list --id $appObjectId `
            --query "[?name=='$credName'].id" -o tsv 2>$null

        if ($existingCred) {
            Write-Ok 'Federated credential already present.'
        }
        elseif ($PSCmdlet.ShouldProcess($credName, 'Create federated credential')) {
            $credJson = @{
                name        = $credName
                issuer      = $Issuer
                subject     = $Subject
                description = 'Azure DevOps workload identity federation'
                audiences   = @('api://AzureADTokenExchange')
            } | ConvertTo-Json -Compress

            $tempFile = New-TemporaryFile
            Set-Content -Path $tempFile -Value $credJson -Encoding utf8
            try {
                az ad app federated-credential create --id $appObjectId --parameters "@$tempFile" --output none
                Write-Ok 'Created. No secret exists for this identity.'
            }
            finally {
                Remove-Item $tempFile -Force -ErrorAction SilentlyContinue
            }
        }
    }
}
else {
    Write-Step 'Client secret'
    if ($PSCmdlet.ShouldProcess($clientId, 'Create client secret')) {
        $clientSecret = az ad app credential reset `
            --id $clientId `
            --append `
            --display-name "pipeline-$(Get-Date -Format yyyyMMdd)" `
            --years ([math]::Max(1, [math]::Ceiling($SecretExpiryMonths / 12))) `
            --query password -o tsv
        Write-Ok 'Created. It is shown once below and cannot be retrieved again.'
    }
}

# --- role assignments --------------------------------------------------------

$scope = if ($ResourceGroupScope) {
    "/subscriptions/$SubscriptionId/resourceGroups/$ResourceGroupScope"
}
else {
    "/subscriptions/$SubscriptionId"
}

Write-Step "Role assignments at $scope"

# Contributor creates resources; RBAC Administrator lets Terraform create the role
# assignments this configuration declares. Deliberately not Owner.
$roles = @('Contributor', 'Role Based Access Control Administrator')

foreach ($role in $roles) {
    $existing = az role assignment list `
        --assignee $clientId `
        --role $role `
        --scope $scope `
        --query "[0].id" -o tsv 2>$null

    if ($existing) {
        Write-Ok "$role already assigned."
    }
    elseif ($PSCmdlet.ShouldProcess($role, "Assign at $scope")) {
        az role assignment create `
            --assignee-object-id $spObjectId `
            --assignee-principal-type ServicePrincipal `
            --role $role `
            --scope $scope `
            --output none
        Write-Ok "$role assigned."
    }
}

Write-Warn 'Key Vault data-plane access is separate: grant "Key Vault Administrator"'
Write-Warn 'on the vault (or set key_vault_admin_principal_ids in your tfvars) if the'
Write-Warn 'pipeline needs to read or write secrets.'

# --- output ------------------------------------------------------------------

Write-Host ''
Write-Host '--- Azure DevOps service connection values ---' -ForegroundColor Cyan
Write-Host ''
Write-Host "Subscription ID   : $SubscriptionId"
Write-Host "Subscription name : $($account.name)"
Write-Host "Tenant ID         : $tenantId"
Write-Host "Client ID         : $clientId"
Write-Host "SP object ID      : $spObjectId"

if ($AuthMode -eq 'Oidc') {
    Write-Host ''
    Write-Host 'Paste the Client ID and Tenant ID into the ADO manual federation dialog,' -ForegroundColor Green
    Write-Host 'then verify and save the service connection.' -ForegroundColor Green
    Write-Host ''
    Write-Host 'Pipeline usage: pipelines/templates/auth-oidc.yml' -ForegroundColor Cyan
}
else {
    Write-Host ''
    Write-Host "Client secret     : $clientSecret" -ForegroundColor Yellow
    Write-Host ''
    Write-Host 'Store that secret now -- it cannot be retrieved again.' -ForegroundColor Yellow
    Write-Host 'Put it in a Key Vault and link it to an ADO variable group rather than' -ForegroundColor Yellow
    Write-Host 'pasting it into a pipeline variable.' -ForegroundColor Yellow
    Write-Host ''
    Write-Host "Set a calendar reminder to rotate before it expires (~$SecretExpiryMonths months)." -ForegroundColor Yellow
    Write-Host ''
    Write-Host 'Pipeline usage: pipelines/templates/auth-spn.yml' -ForegroundColor Cyan
}
Write-Host ''
