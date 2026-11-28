param(
    [string]$GodotPath = '',
    [string]$ToolRoot = (Join-Path $env:USERPROFILE 'Tools/animation')
)

. "$PSScriptRoot/kimodo_environment.ps1" -ToolRoot $ToolRoot
$repoRoot = (Resolve-Path "$PSScriptRoot/../../../..").Path
$gameDir = Join-Path $repoRoot 'game'
if (!$GodotPath) { $GodotPath = $env:GODOT }
if (!$GodotPath) {
    $GodotPath = Join-Path $env:USERPROFILE 'Downloads/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe'
}
if (!(Test-Path -LiteralPath $GodotPath)) { throw 'Supply -GodotPath pointing to the Godot console executable.' }
$preview = Join-Path $ToolRoot 'outputs/live-preview.json'
Invoke-Checked $KimodoPython @("$PSScriptRoot/export_preview.py", '--output', $preview,
    (Join-Path $ToolRoot 'outputs/front-kick-verified/motion.npz'),
    (Join-Path $ToolRoot 'outputs/side-step-verified/motion.npz'))
Invoke-Checked $GodotPath @('--headless', '--path', $gameDir, '--import')
$logDir = Join-Path $ToolRoot 'outputs'
$arguments = @('--path', "`"$gameDir`"", '--windowed', '--resolution', '1440x810',
    '--script', 'res://actors/player/generated_motion_preview.gd', '--', "`"--motion-preview=$preview`"")
Start-Process -FilePath $GodotPath -ArgumentList $arguments -WindowStyle Normal `
    -RedirectStandardOutput (Join-Path $logDir 'live-preview.log') `
    -RedirectStandardError (Join-Path $logDir 'live-preview-errors.log')
