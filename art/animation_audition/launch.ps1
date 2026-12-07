param([switch]$Arena, [switch]$Capture, [switch]$Live, [switch]$Verify, [switch]$VerifyControls)
$repo = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
if (-not $env:GODOT) { throw "Set GODOT to the Godot 4.7 console executable." }
$scriptPath = if ($Live -or $Verify) { "../art/animation_audition/live.gd" } else { "../art/animation_audition/audition.gd" }
$arguments = @("--path", (Join-Path $repo "game"), "--windowed", "--resolution", "1440x810", "--script", $scriptPath, "--")
if ($Arena) { $arguments += "--arena" }
if ($Capture) { $arguments += "--capture" }
if ($Verify) { $arguments += "--verify" }
if ($VerifyControls) { $arguments += "--verify-controls" }
& $env:GODOT @arguments
