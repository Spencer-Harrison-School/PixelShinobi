# TripoSG Ronin Shinobi trial (T-116)

Generated locally on 2026-12-02 using the supplied Ronin pose sheet. The current gameplay
model is unchanged. This directory is on branch `codex/T-116-triposg-player-trial` in the
`PixelMages-T116` worktree.

## Results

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

**This is a modeling candidate, not an animated player replacement.** TripoSG supplies no
rig, skin weights, animation clips, UV texture maps, semantic material regions, separate cloth,
or our tool sockets. Production use needs cleanup/retopology, material assignment, rig and
skin transfer, cloth separation, and animation deformation checks. The current model has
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
