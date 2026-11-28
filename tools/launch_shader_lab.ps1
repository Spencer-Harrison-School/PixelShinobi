param(
    [string]$GodotPath = ""
)

if ([string]::IsNullOrWhiteSpace($GodotPath)) {
    if (-not [string]::IsNullOrWhiteSpace($env:GODOT)) {
        $GodotPath = $env:GODOT
    } else {
        $GodotPath = "C:\Users\Spenc\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
    }
}

$RepoRoot = Split-Path -Parent $PSScriptRoot
$GameDir = Join-Path $RepoRoot "game"

Write-Host "Launching Pixel Mages Live Shader Lab..." -ForegroundColor Cyan
Write-Host "Hot-reloading shaders from: $GameDir\render\shaders\lab" -ForegroundColor Green
& $GodotPath --path $GameDir res://render/shader_lab.tscn
