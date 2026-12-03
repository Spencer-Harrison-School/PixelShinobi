# TripoSG Ronin Shinobi trial (T-116)

Generated locally on 2026-12-02 using the supplied Ronin pose sheet. The default gameplay
model is unchanged. This directory contains the source assets and comparison tools from T-116.

## Shader Lab option

Launch the normal Shader Lab (`tools/launch_shader_lab.ps1`). In the left sidebar, use
**Player** under **Mode** to choose **Current Ronin** or **TripoSG Ronin (trial)**. **F8**
switches between them. The current Ronin remains the default.

Selection applies to the animation preview and all live combat modes, including Game View.
Animation-review onion skins also follow the selected model. Switching preserves the same
live skeleton, animation phase, tools and gameplay state. No special launcher is needed.
See `output/native_lab_selector.png` for the selector location.

## Playable rigged comparison

The follow-up includes a skinned gameplay candidate. Run from PowerShell:

```powershell
& 'C:/Users/Spenc/Projects/PixelMages-T116/art/characters/triposg_trial/launch_gameplay_comparison.ps1'
```

Press **F8** to switch between TripoSG and the current player during the same fight. Normal
controller/keyboard controls, collisions, damage, chakra, attack timing and enemies remain
the existing game's. The launcher starts with TripoSG; add `-Current` to start with the
original player. Add `-Lab` to use the existing Shader Lab for animation inspection and live
combat; this path delegates switching to the native Player selector. The default game
and its player asset are unchanged.

- Runtime asset: `game/actors/player/model/triposg_trial/ronin_triposg_rigged.glb`.
- Editable source: `output/ronin_triposg_rigged.blend` (original donor hidden).
- Pose review: `output/rig_pose_review.png`.
- Matched paused captures: `output/gameplay_arena/*_detail.png` and
  `output/gameplay_lab/*_detail.png`, named by action and model. Each pair uses the identical
  live skeleton pose. Full viewport captures remain available locally alongside them.
- Build and validation details: `output/rig_report.json`.

The asset preserves the current GLB's **157 joints and 38 authored clips**, node transforms,
skin inverse binds and original animation buffer bytes exactly. Only mesh payload/materials
change. The candidate has 59,726 triangles and 31,069 vertices after fitting/separation. It
uses four normalized bone influences per vertex. The live toggle retains the same mesh
instance, Skeleton3D, animator, cloth modifiers, tool mounts and dash ghost cache. Skin bind
indices are explicitly remapped by bone name, and the renderer/lab material caches are
refreshed without resetting the current animation or weave state.

Weight transfer uses constrained nearest source triangles and barycentric interpolation.
The arms are fitted to the unchanged original rest pose. The generated robe is separated
from fused body connections; weights are smoothed within the resulting surfaces. Robe
vertices retain 65% transferred chain motion with a 35% hip anchor before smoothing to
limit stretching of its fused layers. Tiny disconnected debris below 32 triangles is removed
before separation. Low boot edges are kept with the feet, not assigned to robe chains.

This is ready for **gameplay evaluation**, with remaining art limitations: garment openings
and clipping at deep bends, approximate glove/finger articulation and weapon grip fit, and
an approximate untextured palette. The shoulder armor uses the existing armor material
response, but there are no distinct generated eye or markings surfaces. It is not a fully
retopologized production character; the robe's fused layers cannot reproduce every separate
cloth piece of the current player.

Rebuild the rigged variant from this worktree:

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --factory-startup --python art/characters/triposg_trial/rig_model.py
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --factory-startup --python art/characters/triposg_trial/render_rig_poses.py
& $env:GODOT --headless --path game --import
```

Automated in-engine checks use the same launcher, with `--qa=<absolute directory>` after
Godot's `--` separator (`--lab` selects the lab). They drive actual idle/run/kick/dash/sword/
weave actions and assert model swaps preserve every live bone pose and the current
animation clip. QA capture mode temporarily disables enemy AI and boosts player health;
the interactive launcher does neither. Both scene checks passed without script/runtime
errors; the arena retains the baseline seven texture RID shutdown warnings.

## Original static results

- `output/comparison_clay.png`: current player above, TripoSG below; front, three-quarter,
  side and back at identical height, camera and clay shading. The current rig is posed into
  an approximate A-pose. TripoSG is its generated static pose.
- `output/shader_lab_comparison.png`, `output/arena_comparison.png`: both candidates in
  the existing Forward+ scenes. Left is the current player, right is the static TripoSG mesh.
  The capture helper applies neutral stylized materials, although the current model's
  existing material/nature processing and pose can still differ. Use the Blender render
  for the controlled geometry comparison.
- `output/ronin_triposg_source.glb`: original corrected extraction, 1,210,080 triangles.
- `output/ronin_triposg_60k.glb`: 59,998 triangles, preserving more costume detail.
- `output/ronin_triposg_20k.glb`: 19,997 triangles, more visibly faceted.
- `output/ronin_triposg_comparison.glb`: 60k version centered and scaled to the current
  player's 1.858 m height, feet aligned. Godot uses +Y up and +Z forward.
- `output/latents.pt`: final generated latent; permits extraction without repeating generation.
- `output/generation.json`, `output/comparison.json`: settings, hashes, dimensions and counts.

The result preserves a recognizable hood, mask, asymmetrical shoulder armor, belt tassels,
torn sleeves and robe, and wrapped legs. The inferred back is much simpler than the front;
the source sheet's other views are not simultaneous conditioning inputs. Small details and
fingers are fused or noisy. The mesh has open boundaries and small disconnected components
(108 after 60k simplification); it is not a clean watertight production mesh. This trial's CPU
extraction also differs from upstream's CUDA dual-marching-cubes extraction.

**The original static outputs are modeling candidates.** TripoSG supplies no
rig, skin weights, animation clips, UV texture maps, semantic material regions, separate cloth,
or our tool sockets. The follow-up above adds transferred rigging and palette assignments;
production use still needs retopology and further deformation/cloth polish. The current model has
177,104 triangles across 16 mesh primitives and already has the game's rig and animations.

## Reference preparation

`reference_sheet.png` is the original attachment. `reference_apose.png` is an AI-isolated,
redrawn A-pose reference made with the built-in imagegen tool; it is not a pixel-exact crop.
See `reference_prompt.txt` for the full prompt. The resulting transparent PNG goes through
TripoSG's existing `prepare_image`, which composites onto white and pads it. The exact
conditioned RGB input is saved as `output/conditioned_input.png`. BRIA was not downloaded,
loaded, or used: the transparent alpha bypasses background removal.

## Isolated installation

Tools and weights live outside the game repo:

```powershell
$tool = 'C:/Users/Spenc/Tools/TripoSG'
$trial = 'C:/Users/Spenc/Projects/PixelMages-T116/art/characters/triposg_trial'
git clone https://github.com/VAST-AI-Research/TripoSG.git $tool
git -C $tool checkout fc5c40990181e2a756c4e0b1c2f4d6b5202faf8c
uv venv --python 3.10 "$tool/.venv"
uv pip install --python "$tool/.venv/Scripts/python.exe" -r "$trial/requirements-windows.txt" --extra-index-url https://download.pytorch.org/whl/cu124 --index-strategy unsafe-best-match
```

`requirements-windows.txt` records the installed dependency versions. Python is 3.10.0;
PyTorch is 2.6.0+cu124. The upstream requirements' NumPy 1.22.3 pin was replaced by 1.26.4
for this Windows environment. `diso` is deliberately absent because it has no compatible
Windows binary wheel here. No global Python packages, Godot plugins or addons were installed.

```powershell
& "$tool/.venv/Scripts/python.exe" -u "$trial/run_trial.py" --model-revision 2c1c516d22d58db486a058d98d31bb6177344e06
& "$tool/.venv/Scripts/python.exe" "$trial/prepare_comparison.py"
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --python "$trial/render_comparison.py"
```

The runner downloads the pinned `VAST-AI/TripoSG` weights automatically. It uses fp16,
CPU model offload, 2048 latent tokens, seed 42, 50 steps, guidance 7, octree depth 9 and
4096-point decoder chunks. On the RTX 4060 8 GB, denoising took about 31 seconds. Corrected
decoding plus export/simplification from the saved latent took about 40 seconds; these are
separate timings, not an end-to-end benchmark. First loading and downloads add time.

To re-extract exactly the saved latent:

```powershell
& "$tool/.venv/Scripts/python.exe" -u "$trial/run_trial.py" --model-revision 2c1c516d22d58db486a058d98d31bb6177344e06 --latents "$trial/output/latents.pt"
& "$tool/.venv/Scripts/python.exe" "$trial/prepare_comparison.py"
```

## Windows extraction adaptation and checks

The runner keeps upstream model and decoder code unchanged. When `diso` is unavailable,
it supplies the narrow `DiffDMC` call used by upstream with CPU scikit-image marching cubes.
It extracts only cells surrounded by valid queried SDF samples (a full 3x3x3 erosion mask).
This avoids inventing inner shells at unqueried volume boundaries. A reviewer reproduced
the initial invalid fill on a sparse sphere, verified the corrected mask produces one
watertight sphere, and requested the correction before accepting the output. The initial
unmasked export was overwritten; `initial_attempt.log` is retained for provenance only.

GLB exports explicitly include vertex normals; Godot's runtime `GLTFDocument` path needs
them for proper lighting. The normalized mesh was loaded and captured in both the Shader Lab
and arena with the current Vulkan Forward+ pipeline. No new scene or gameplay replacement
was added. The capture is a static appearance check, not a rigging or combat test.

The arena capture log contains material-null diagnostics during scene teardown after the
image is saved, plus seven leaked texture RID warnings. A baseline unmodified arena run
also reports the seven texture RID shutdown warnings, but not the material diagnostics.
Both captured images were visually checked with correct normal-based lighting; the
teardown diagnostics remain a limitation of this temporary capture helper.

```powershell
$repo = 'C:/Users/Spenc/Projects/PixelMages-T116'
& $env:GODOT --headless --path "$repo/game" --import
& $env:GODOT --path "$repo/game" --script "$trial/capture_comparison.gd" -- --mesh="$trial/output/ronin_triposg_comparison.glb" --out="$trial/output"
& $env:GODOT --path "$repo/game" --script "$trial/capture_comparison.gd" -- --arena --mesh="$trial/output/ronin_triposg_comparison.glb" --out="$trial/output"
```

## Upstream references

- Code: https://github.com/VAST-AI-Research/TripoSG
- Weights: https://huggingface.co/VAST-AI/TripoSG
- Code/model are labeled MIT; upstream `NOTICE` also identifies separately licensed
  dependencies. This trial bypasses the BRIA model but does not replace a complete license
  review for a shipping toolchain.
