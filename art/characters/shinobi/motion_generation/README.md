# Kimodo offline animation pilot

Task: T-029. This tool generates review assets outside the repository. It does not
replace the mage GLB or change Godot combat, hitboxes, movement, or animation timing.

## Local installation

- Tool checkout: `C:/Users/Spenc/Tools/animation/kimodo`
- Python environment: `C:/Users/Spenc/Tools/animation/kimodo-env`
- Model cache: `C:/Users/Spenc/Tools/animation/cache/huggingface`
- Trial outputs: `C:/Users/Spenc/Tools/animation/outputs`
- Upstream revision: `e1c219c99b4b94ba48be1fb6a1cbc64ecee4c954`
- Motion model: `nvidia/Kimodo-SOMA-RP-v1.2`
- Tested GPU: RTX 4060, 8188 MiB. Python 3.10; Torch 2.11.0+cu128.

Run the following from this worktree's root:

```powershell
& ./art/characters/shinobi/motion_generation/setup_kimodo.ps1
```

Prerequisites are `uv`, Git, and Visual Studio with C++ build tools. Setup builds
the native MotionCorrection module; it installs no Godot or Blender addons.
`requirements-windows.txt` records the tested environment and constrains the
Kimodo dependency install. The source checkout must match the pinned revision;
the setup script refuses to replace an existing different checkout.

The 8B text encoder runs on CPU so the motion model can use the 8 GB GPU. Allow
substantial system RAM and roughly 16 GB for the base text weights, plus tools,
caches and the motion model. First-run download/load time is separate from motion
inference. Scripts set environment variables for their process; no machine-wide
Python, PATH or CUDA changes are needed.

The text encoder depends on gated `meta-llama/Meta-Llama-3-8B-Instruct` weights.
Use an approved Hugging Face account and authenticate locally, never in source:

```powershell
$env:HF_HOME = 'C:/Users/Spenc/Tools/animation/cache/huggingface'
& 'C:/Users/Spenc/Tools/animation/kimodo-env/Scripts/hf.exe' auth login
```

## Generate a trial

```powershell
& ./art/characters/shinobi/motion_generation/generate_kimodo.ps1 -Preset front_kick
& ./art/characters/shinobi/motion_generation/generate_kimodo.ps1 -Preset locomotion
```

`-ToolRoot` supports a different external installation directory. Custom input:

```powershell
& ./art/characters/shinobi/motion_generation/generate_kimodo.ps1 `
  -Preset custom -Prompt 'A person side steps to the right.' -Duration 1.2 `
  -Constraints C:/Users/Spenc/Tools/animation/outputs/c3d-side-step/constraints.json
```

Options include `-Seed`, `-Steps`, `-OutputStem` and `-Constraints`. Durations are
sampled at 30 Hz. Each successful run writes NPZ, standard-T-pose BVH, technical
generation statistics and a run manifest. Native foot/constraint cleanup is enabled.
Validation checks finite numeric arrays, 77-joint output, expected frame count and
agreement with BVH. Passing these checks is not visual or gameplay acceptance.

`generate_motion.py` uses Kimodo's supported custom-text-encoder API. The upstream
CLI under Transformers 5.1 produced missing LoRA keys when automatically loading
the MNTP adapter into its custom Llama class. Our loader explicitly loads the base
model, then MNTP, then supervised adapters; every adapter tensor is compared with
its downloaded checkpoint before merging. Use this launcher for trials. Earlier
`front-kick-pilot` and `front-kick-capture-root` outputs preceded that correction
and should not be used for quality comparisons.

## Existing capture library

The human supplied 142 C3D captures in the original workspace's `poses/` folder.
The separate worktree does not copy or modify those untracked originals.

| Folder | Captures |
|---|---:|
| Male1Running_c3d | 27 |
| Male1Walking_c3d | 29 |
| Male2MartialArtsExtended_c3d | 4 |
| Male2MartialArtsKicks_c3d | 23 |
| Male2MartialArtsPunches_c3d | 18 |
| Male2MartialArtsStances_c3d | 18 |
| MartialArtsWalksTurns_c3d | 23 |

Read a library or prepare one capture:

```powershell
. ./art/characters/shinobi/motion_generation/kimodo_environment.ps1
& $KimodoPython ./art/characters/shinobi/motion_generation/prepare_c3d.py `
  C:/Users/Spenc/Projects/PixelMages/poses `
  --output C:/Users/Spenc/Tools/animation/outputs/c3d-inventory.json
& $KimodoPython ./art/characters/shinobi/motion_generation/prepare_c3d.py `
  'C:/Users/Spenc/Projects/PixelMages/poses/Male2MartialArtsKicks_c3d/G3 - front kick.c3d' `
  --duration 1.2 --output C:/Users/Spenc/Tools/animation/outputs/c3d-front-kick
```

The reader supports these Z-up captures, converts their declared units to meters,
and retains marker validity, labels and original sample rate in `markers.npz`.
It exports waist-derived **root path and heading only** in `constraints.json`,
canonicalized to start at XZ origin facing +Z. `--duration` retimes that root path,
not the body mechanics. Its metadata explicitly records this limitation.

The front-kick capture has 277 frames at 120 Hz, 41 markers and no missing markers.
`E10 - side step right.c3d` has complete waist markers and can supply a locomotion
path. `Run C1 - Stand to Run.c3d` has waist gaps and is deliberately rejected for
constraint export. No automatic interpolation conceals marker loss.

These are marker trajectories, not ready-made bone rotations. Using the actual
chamber/impact/guard poses requires calibrated marker-to-skeleton fitting and then
SOMA-to-shinobi retargeting. The supplied calibration files are available for that
next step. Do not describe root-path constraints as preserving the captured kick.

## Installation diagnostic

```powershell
. ./art/characters/shinobi/motion_generation/kimodo_environment.ps1
& $KimodoPython ./art/characters/shinobi/motion_generation/smoke_test_kimodo.py `
  --output C:/Users/Spenc/Tools/animation/outputs/install-diagnostic/motion
& $KimodoPython ./art/characters/shinobi/motion_generation/validate_motion.py `
  C:/Users/Spenc/Tools/animation/outputs/install-diagnostic/motion.npz --expected-frames 30
```

The empty-text diagnostic runs 5 denoising steps, post-processing and BVH export
without Llama. It passed on the RTX 4060 with ~1144 MiB peak CUDA tensor allocation;
this excludes the CPU text encoder, driver allocations and other GPU processes.
It is not a motion-quality benchmark.

Verified trials on 2026-11-27:

| Trial | Frames | Result |
|---|---:|---|
| Front kick with capture-derived root path | 36 | NPZ/BVH, finite rotations and samples, both text adapters verified |
| Right side step with capture-derived root path | 36 | Same checks passed |

Each trial used seed 29, 100 steps and native post-processing. Model load plus
text encoding, generation and export took about 65 seconds inside Python (about
77 seconds including process startup and validation for the front kick). Peak
CUDA tensor allocation was about 1145 MiB; the 8B encoder used system RAM.
The front-kick smooth root differed from its requested path by 4.94 cm on average
and 11.22 cm at worst after processing. Constraints are therefore approximate;
neither trial has passed visual or gameplay acceptance.

## Live motion review

```powershell
& 'C:/Users/Spenc/Projects/PixelMages-codex-T029/art/characters/shinobi/motion_generation/launch_preview.ps1'
```

This opens the existing shader-lab stage with a neutral reference mannequin driven
by the generated joint positions. Choose Front kick or Side step, pause, scrub,
adjust speed, or disable in-place preview to see the generated root travel. Drag
the stage to orbit and use the mouse wheel to zoom. Clips repeat and may jump at
the loop seam; these trials are not seamless loops. The regular
`tools/launch_shader_lab.ps1` still opens the original mage/shader workflow.

`export_preview.py` produces the external `outputs/live-preview.json` from the
verified NPZ files. `game/actors/player/generated_motion_preview.gd` reuses the lab
scene without editing its controller or replacing the mage GLB. Its `.uid` is
included. Godot import and live Forward+ playback passed; the generated poses are
still awaiting retargeting and visual acceptance.

## Before production use

Fit source marker poses, preserve selected combat beats, retarget to the actual
shinobi rig, handle cloth separately, reconcile generated travel with gameplay
movement, and align contact poses with startup/active/recovery windows. Compare at
the shipped camera and pixel resolutions and record cleanup time. Runtime exports
must remain ordinary baked assets; the game must not depend on this environment.

Upstream code is Apache 2.0; SOMA motion weights use the NVIDIA Open Model Agreement.
The Llama base weights and text adapters have their own terms. Bundled upstream
sample animations are excluded from these generated trials.

References: [Kimodo](https://github.com/nv-tlabs/kimodo),
[constraints](https://research.nvidia.com/labs/sil/projects/kimodo/docs/user_guide/constraints.html),
[skeletons](https://research.nvidia.com/labs/sil/projects/kimodo/docs/key_concepts/skeleton.html).
