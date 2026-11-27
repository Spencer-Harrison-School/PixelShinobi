[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$GodotPath = $env:GODOT,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$GutArguments
)

$ErrorActionPreference = 'Stop'
if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    Write-Error 'Set GODOT to the Godot 4.7 console executable, or pass -GodotPath.'
    exit 1
}

$projectPath = Join-Path $PSScriptRoot '../game'
& $GodotPath --headless --path $projectPath --import
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

Push-Location $projectPath
try {
    & $GodotPath --headless --path $projectPath -s addons/gut/gut_cmdln.gd -gexit @GutArguments
    $testExitCode = $LASTEXITCODE
} finally {
    Pop-Location
}
exit $testExitCode
