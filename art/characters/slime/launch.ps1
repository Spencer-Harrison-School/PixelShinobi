param([switch]$Lab, [switch]$Capture, [switch]$SwipeCapture)
$repo = Split-Path -Parent (Split-Path -Parent (Split-Path -Parent $PSScriptRoot))
if (-not $env:GODOT) { throw "Set GODOT to the Godot 4.7 console executable." }
$arguments = @("--path", (Join-Path $repo "game"), "--windowed", "--resolution", "1440x810")
if ($SwipeCapture) { $arguments += @("--script", "../art/characters/slime/capture_swipe.gd") }
elseif ($Capture) { $arguments += @("--script", "../art/characters/slime/capture.gd") }
elseif ($Lab) { $arguments += "res://render/shader_lab.tscn" }
else { $arguments += "res://rooms/arena_main.tscn" }
& $env:GODOT @arguments
