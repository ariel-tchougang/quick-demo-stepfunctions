<#
Deletes one demo, or all three: the stack (and the table with its data), then the Lambda logs.

  .\cleanup.ps1 -Demo saga
  .\cleanup.ps1 -Demo all
  Other options: -Region (default eu-central-1), -AwsProfile
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('approval', 'saga', 'retry', 'all')]
    [string]$Demo,
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')

$demos = if ($Demo -eq 'all') { @('approval', 'saga', 'retry') } else { @($Demo) }
$failed = $false
foreach ($d in $demos) {
    $stack = Get-StackName $d
    Write-Host "`n== Deleting $stack in $Region" -ForegroundColor Cyan
    sam delete --stack-name $stack --no-prompts @(Get-AwsArgs)
    if ($LASTEXITCODE -ne 0) { $failed = $true; continue }

    # Lambda creates its log groups itself, so the stack doesn't delete them
    $groups = aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/$stack-" `
        --query 'logGroups[].logGroupName' --output text @(Get-AwsArgs)
    Assert-Ok 'Listing the log groups'
    foreach ($group in ("$groups" -split '\s+' | Where-Object { $_ -and $_ -ne 'None' })) {
        aws logs delete-log-group --log-group-name $group @(Get-AwsArgs)
        Assert-Ok "Deleting the log group $group"
        Write-Host "Deleted the log group $group"
    }
}
if ($failed) { throw 'At least one stack was not deleted: see above.' }
Write-Host "`nDone." -ForegroundColor Green
