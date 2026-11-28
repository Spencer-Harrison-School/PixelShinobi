param(
    [ValidateSet('front_kick', 'locomotion', 'custom')][string]$Preset = 'front_kick',
    [string]$Prompt,
    [double]$Duration = 0,
    [string]$Constraints,
    [int]$Seed = 29,
    [ValidateRange(1, 1000)][int]$Steps = 100,
    [string]$OutputStem,
    [string]$ToolRoot = (Join-Path $env:USERPROFILE 'Tools/animation')
)

. "$PSScriptRoot/kimodo_environment.ps1" -ToolRoot $ToolRoot
if (!(Test-Path $KimodoPython)) { throw 'Run setup_kimodo.ps1 first.' }
if (!$Prompt) {
    switch ($Preset) {
        'front_kick' { $Prompt = 'A person in a fighting stance performs one right front kick and returns to the fighting stance.' }
        'locomotion' { $Prompt = 'A person standing still starts jogging forward and comes to a stop.' }
        'custom' { throw '-Prompt is required with -Preset custom.' }
    }
}
if ($Duration -le 0) { $Duration = if ($Preset -eq 'front_kick') { 1.2 } else { 3.0 } }
if ($Duration -gt 10) { throw 'Use at most 10 seconds per prompt.' }
if (!$OutputStem) {
    $runName = '{0}-{1}-{2}' -f $Preset, (Get-Date -Format 'yyyyMMdd-HHmmss'), $Seed
    $OutputStem = Join-Path $ToolRoot "outputs/$runName/motion"
}
$OutputStem = [IO.Path]::GetFullPath($OutputStem)
New-Item -ItemType Directory -Force -Path (Split-Path $OutputStem) | Out-Null
$generationArgs = @("$PSScriptRoot/generate_motion.py", $Prompt, '--model', 'Kimodo-SOMA-RP-v1.2',
    '--duration', $Duration.ToString([cultureinfo]::InvariantCulture), '--seed', "$Seed",
    '--diffusion_steps', "$Steps", '--output', $OutputStem)
if ($Constraints) {
    if (!(Test-Path -LiteralPath $Constraints)) { throw "Missing constraints: $Constraints" }
    $Constraints = (Resolve-Path -LiteralPath $Constraints).Path
    $generationArgs += @('--constraints', $Constraints)
}
$timer = [Diagnostics.Stopwatch]::StartNew()
Invoke-Checked $KimodoPython $generationArgs
$timer.Stop()
Invoke-Checked $KimodoPython @("$PSScriptRoot/validate_motion.py", "$OutputStem.npz", '--expected-frames', "$( [math]::Floor($Duration * 30) )")
$record = [ordered]@{
    model = 'Kimodo-SOMA-RP-v1.2'; upstream_revision = 'e1c219c99b4b94ba48be1fb6a1cbc64ecee4c954'
    prompt = $Prompt; duration = $Duration; seed = $Seed; diffusion_steps = $Steps
    constraints = $Constraints; text_encoder_device = 'cpu'; postprocess = $true
    elapsed_seconds = $timer.Elapsed.TotalSeconds; output_stem = $OutputStem
    acceptance = 'Technical generation only; retargeting, contact timing and visual approval pending.'
}
$record | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath "$OutputStem.run.json" -Encoding utf8
Write-Host "Generated and validated: $OutputStem.npz and $OutputStem.bvh"
