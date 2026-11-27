# Shinobi Mage rig and placeholder animations

T-018 adds a 29-bone humanoid rig with front/back poncho controls and three
three-bone scarf chains. Source part names drive deterministic skinning; all
vertices have normalized weights with at most four influences. The twelve named
material slots, 1.8 m rest height, feet origin, and +Z Godot facing are preserved.

Rebuild the runtime GLB with Blender 5.x (validated with 5.3):

```powershell
& 'C:/Program Files/Blender Foundation/Blender 5.3/blender.exe' --background --factory-startup --python art/characters/shinobi/rig_and_animate.py
& $env:GODOT --headless --path game --import
```

The builder starts from `source/dusk_courier.glb` through `clean_export.py`;
no hand-edited blend file or Python packages are required. The static export
command remains available, but running `clean_export.py` alone replaces the
runtime asset with the static model. Run `rig_and_animate.py` for the game asset.

`animation_manifest.json` records clip names, durations, and loop settings.
The GLB uses Godot's `-loop` naming convention for idle, run, weave, and twin weave;
the imported names are the unsuffixed names listed below. See the
[Godot import naming documentation](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html).

| Clip | Purpose |
|---|---|
| `idle`, `run`, `dash` | Locomotion |
| `light_1`, `light_2`, `light_3` | Alternating Wind Step kicks; third is the finisher |
| `launcher` | Light-light-heavy rising kick |
| `guard_break` | Light-heavy push kick |
| `charged_heavy` | Longer anticipation into a high kick |
| `dash_strike` | Advancing strike pose |
| `weave`, `twin_weave`, `cast_release` | Hand-sign loops and release |
| `hit`, `death` | Recoil and nonlooping fall |

Clips are placeholders, sampled at 30 fps and in place: gameplay owns movement,
damage windows, charging time, invulnerability and hitboxes. Root translation is
limited to vertical posing. Scarf and poncho follow-through is authored bone motion.
There is no cloth simulation or separate sign pose for each glyph yet.

Run the existing preview scene through the animation chooser:

```powershell
& $env:GODOT --path game --script ../art/characters/shinobi/preview_animations.gd
```

The dropdown plays each clip on the model instantiated by `shinobi_preview.tscn`.
For a still capture, append `-- --animation=launcher --time=0.22 --output=C:/out/launcher.png`.
The output directory must exist. Death uses wider framing to keep the prone pose visible.

Validate the imported skeleton, materials, tracks, loop flags and finite bone poses:

```powershell
& $env:GODOT --headless --path game --script ../art/characters/shinobi/preview_animations.gd -- --validate
```

`animation_contact_sheet.png` shows all fifteen clips at representative poses.
