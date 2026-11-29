param(
    [string]$GodotPath = $env:GODOT
)

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    throw 'Set GODOT to your Godot executable or pass -GodotPath.'
}

$GameDir = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$Scene = 'res://actors/enemies/enemy_reaction_lab.tscn'

Write-Host 'Launching Pixel Mages Enemy Reaction Lab...' -ForegroundColor Cyan
Start-Process -FilePath $GodotPath -ArgumentList @(
    '--path', ('"{0}"' -f $GameDir), '--windowed', '--resolution', '1440x810', $Scene
) -WindowStyle Normal -ErrorAction Stop
