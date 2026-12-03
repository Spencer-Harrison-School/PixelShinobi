param(
    [switch]$Lab,
    [switch]$Current,
    [switch]$SkipImport
)

$ErrorActionPreference = 'Stop'
$repoPath = (Resolve-Path (Join-Path $PSScriptRoot '../../..')).Path
$godotPath = $env:GODOT
if (-not $godotPath -or -not (Test-Path -LiteralPath $godotPath)) {
    throw 'Set GODOT to the Godot 4.7 console executable path before launching.'
}
if (-not $SkipImport) {
    & $godotPath --headless --path (Join-Path $repoPath 'game') --import
    if ($LASTEXITCODE -ne 0) { throw 'Godot import failed.' }
}
$comparisonArgs = @()
if ($Lab) { $comparisonArgs += '--lab' }
if ($Current) { $comparisonArgs += '--current' }
& $godotPath --path (Join-Path $repoPath 'game') --script (Join-Path $PSScriptRoot 'play_comparison.gd') -- @comparisonArgs
exit $LASTEXITCODE
