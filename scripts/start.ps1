<#
Starts an execution with one of the demo's input files, waits for the end, and shows the result.

  .\start.ps1 -Demo saga -Event car-failure          # files in 02-saga\events
  .\start.ps1 -Demo retry -Event deterministic       # files in 03-retry-backoff\events
  .\start.ps1 -Demo approval -Event large-expense    # files in 01-human-approval\events
  Other options: -Region (default eu-central-1), -AwsProfile
#>
param(
    [Parameter(Mandatory)]
    [ValidateSet('approval', 'saga', 'retry')]
    [string]$Demo,
    [string]$Event = '',
    [string]$Region = 'eu-central-1',
    [string]$AwsProfile = ''
)
. (Join-Path $PSScriptRoot 'common.ps1')

$events = Join-Path $Root "$($Folders[$Demo])\events"
$file = Join-Path $events "$($Event -replace '\.json$', '').json"
if (-not $Event -or -not (Test-Path -LiteralPath $file)) {
    $names = (Get-ChildItem -LiteralPath $events -Filter *.json | ForEach-Object BaseName) -join ', '
    throw "Use -Event with one of: $names"
}

$stack = Get-StackName $Demo
$machine = Get-StackOutput $stack 'StateMachineArn'
$execution = aws stepfunctions start-execution --state-machine-arn $machine --input "file://$file" `
    --query executionArn --output text @(Get-AwsArgs)
Assert-Ok 'Starting the execution'
$execution = "$execution".Trim()
Write-Host "Started: $Event"
Write-Host "Console: https://$Region.console.aws.amazon.com/states/home?region=$Region#/v2/executions/details/$execution"

# A request for approval waits for a human: no point waiting here
$wait = if ($Demo -eq 'approval') { 10 } else { 120 }
$deadline = (Get-Date).AddSeconds($wait)
do {
    Start-Sleep -Seconds 2
    $status = "$(aws stepfunctions describe-execution --execution-arn $execution --query status --output text @(Get-AwsArgs))".Trim()
    Assert-Ok 'Reading the execution'
} while ($status -eq 'RUNNING' -and (Get-Date) -lt $deadline)

Write-Host "Status: $status" -ForegroundColor $(if ($status -eq 'SUCCEEDED') { 'Green' } elseif ($status -eq 'RUNNING') { 'Yellow' } else { 'Red' })
switch ($status) {
    'SUCCEEDED' {
        aws stepfunctions describe-execution --execution-arn $execution --query output --output text @(Get-AwsArgs)
    }
    'RUNNING' {
        if ($Demo -eq 'approval') { Write-Host 'The execution is waiting for a decision: open the approval e-mail.' }
        else { Write-Host 'Still running: follow it in the console.' }
    }
    default {
        aws stepfunctions describe-execution --execution-arn $execution --query '[error, cause]' --output text @(Get-AwsArgs)
    }
}

if ($Demo -eq 'saga') {
    Write-Host "`nBookings table:"
    aws dynamodb scan --table-name (Get-StackOutput $stack 'BookingsTableName') --output table @(Get-AwsArgs) `
        --query 'sort_by(Items, &tripId.S)[].[tripId.S, service.S, status.S]'
}
