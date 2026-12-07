param([switch]$Arena, [switch]$Capture)
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $env:GODOT) { throw "Set GODOT to the Godot 4.7 console executable." }
$arguments = @("--path", (Join-Path $repo "game"), "--windowed", "--resolution", "1440x810", "--script", "../art/animation_audition/audition.gd", "--")
if ($Arena) { $arguments += "--arena" }
if ($Capture) { $arguments += "--capture" }
& $env:GODOT @arguments
