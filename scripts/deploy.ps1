<#
Deploys one demo, or all three. Run it again after a change: it only updates what changed.

  .\deploy.ps1 -Demo saga
  .\deploy.ps1 -Demo approval -Email you@example.com
  .\deploy.ps1 -Demo all -Email you@example.com
  Other options: -Region (default eu-central-1), -AwsProfile
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('approval', 'saga', 'retry', 'all')]
    [string]$Demo,
    [string]$Email = '',
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')

$demos = if ($Demo -eq 'all') { @('approval', 'saga', 'retry') } else { @($Demo) }
# Checked before anything is deployed
if ($demos -contains 'approval' -and -not $Email) {
    throw 'The approval demo sends an e-mail: add -Email you@example.com'
}

foreach ($d in $demos) {
    $stack = Get-StackName $d
    $params = @()
    if ($d -eq 'approval') { $params = @('--parameter-overrides', "ApproverEmail=$Email") }

    Write-Host "`n== Deploying $stack ($($Folders[$d])) in $Region" -ForegroundColor Cyan
    # No "sam build" needed: the functions use only the AWS SDK, which Lambda provides
    sam deploy --template-file (Join-Path $Root "$($Folders[$d])\template.yaml") --stack-name $stack `
        --capabilities CAPABILITY_IAM --resolve-s3 --no-confirm-changeset --no-fail-on-empty-changeset `
        @params @(Get-AwsArgs)
    Assert-Ok "Deploying $stack"
}

Write-Host "`nDone." -ForegroundColor Green
if ($demos -contains 'approval') {
    Write-Host "Approval demo: open the e-mail `"AWS Notification - Subscription Confirmation`" sent to $Email"
    Write-Host 'and click "Confirm subscription". Without this, no approval e-mail arrives.'
}
