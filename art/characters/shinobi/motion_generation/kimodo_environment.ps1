param([string]$ToolRoot = (Join-Path $env:USERPROFILE 'Tools/animation'))

$ErrorActionPreference = 'Stop'
$env:HF_HOME = Join-Path $ToolRoot 'cache/huggingface'
$env:HF_HUB_DISABLE_SYMLINKS_WARNING = '1'
# The 8B text encoder does not fit alongside the motion model on an 8 GB GPU.
$env:TEXT_ENCODER_DEVICE = 'cpu'
$env:TEXT_ENCODER_MODE = 'local'
$env:LOCAL_CACHE = 'true'
$KimodoPython = Join-Path $ToolRoot 'kimodo-env/Scripts/python.exe'

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) { throw "$Program failed with exit code $LASTEXITCODE" }
}
