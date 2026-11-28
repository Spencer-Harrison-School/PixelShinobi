param([string]$ToolRoot = (Join-Path $env:USERPROFILE 'Tools/animation'))

. "$PSScriptRoot/kimodo_environment.ps1" -ToolRoot $ToolRoot
$revision = 'e1c219c99b4b94ba48be1fb6a1cbc64ecee4c954'
$source = Join-Path $ToolRoot 'kimodo'
New-Item -ItemType Directory -Force -Path $ToolRoot | Out-Null
if (!(Test-Path (Join-Path $source '.git'))) {
    Invoke-Checked git @('clone', '--no-checkout', 'https://github.com/nv-tlabs/kimodo.git', $source)
    Invoke-Checked git @('-C', $source, 'checkout', '--detach', $revision)
}
$current = & git -C $source rev-parse HEAD
if ($LASTEXITCODE -ne 0) { throw 'Cannot inspect Kimodo source revision.' }
if ($current -ne $revision) {
    throw "Expected Kimodo $revision; found $current. Use a separate ToolRoot or explicitly check out the pinned revision."
}
if (!(Test-Path $KimodoPython)) {
    Invoke-Checked uv @('venv', '--python', '3.10', (Join-Path $ToolRoot 'kimodo-env'))
}
Invoke-Checked uv @('pip', 'install', '--python', $KimodoPython, 'torch==2.11.0', '--index-url', 'https://download.pytorch.org/whl/cu128')
Invoke-Checked uv @('pip', 'install', '--python', $KimodoPython, 'cmake==3.31.10', 'pybind11==2.11.1', 'ezc3d==1.7.2', 'peft==0.18.0')
$savedPath = $env:PATH
try {
    $env:PATH = (Join-Path $ToolRoot 'kimodo-env/Scripts') + ';' + $env:PATH
    # CMake discovers the installed Visual Studio C++ toolchain.
    Invoke-Checked uv @('pip', 'install', '--python', $KimodoPython, '--constraint', "$PSScriptRoot/requirements-windows.txt", '--editable', $source)
} finally { $env:PATH = $savedPath }
Invoke-Checked $KimodoPython @('-c', 'import torch, motion_correction; from kimodo import load_model; print(torch.__version__, torch.cuda.is_available()); assert torch.cuda.is_available(), "CUDA is required for this pilot"')
Write-Host 'Kimodo installed. Run generate_kimodo.ps1 -Preset front_kick or -Preset locomotion.'
Write-Host 'First generation downloads the motion model and an approximately 16 GB text encoder.'
