# Shared by the other scripts. Reads nothing and changes nothing by itself.
$ErrorActionPreference = 'Stop'
$Root = Split-Path $PSScriptRoot -Parent
$Folders = @{ approval = '01-human-approval'; saga = '02-saga'; retry = '03-retry-backoff' }

function Get-StackName([string]$Demo) { return "sfn-demo-$Demo" }

function Get-AwsArgs {
    $list = @('--region', $Region)
    if ($AwsProfile) { $list += @('--profile', $AwsProfile) }
    return $list
}

function Assert-Ok([string]$What) {
    if ($LASTEXITCODE -ne 0) { throw "$What failed (exit code $LASTEXITCODE)." }
}

# Returns one output of a stack
function Get-StackOutput([string]$Stack, [string]$Key) {
    $value = aws cloudformation describe-stacks --stack-name $Stack --output text @(Get-AwsArgs) `
        --query "Stacks[0].Outputs[?OutputKey=='$Key'].OutputValue"
    Assert-Ok "Reading the stack $Stack (is the demo deployed in $($Region)?)"
    if (-not $value -or $value -eq 'None') { throw "The stack $Stack has no output named $Key." }
    return "$value".Trim()
}
