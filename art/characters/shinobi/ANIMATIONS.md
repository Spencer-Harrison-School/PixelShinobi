# Shinobi Mage rig and placeholder animations

> **Legacy (2026-11-29).** The Ronin Shinobi (`art/characters/ronin_shinobi/`, T-054) replaced
> this model in the game. Gameplay clips are now reviewed in the Shader Lab
> (`tools/launch_shader_lab.ps1`, **F2** for review mode). The old preview scene, its
> `preview_animations.gd` driver and the standalone combat animation lab were removed in T-077.
> The notes below are kept as history for the `rig_and_animate.py` sources.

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

Preview clips in the Shader Lab's ANIMATIONS list or its review mode (F2). For stills, use the
Shader Lab capture scripts in `art/characters/ronin_shinobi/` (`capture_run.gd`,
`capture_weave.gd`).

`animation_contact_sheet.png` shows all fifteen clips at representative poses.

## Fluid martial arts (T-033)

`martial_moves.json` defines 24 production-source strikes (eight light/four heavy per style). `rig_and_animate.py` bakes authored guard, anticipation, contact, re-chamber and exit poses at 60 fps; existing clips remain available for previews and integration. Generated motion remains available in the independent T-029 worktree; these first libraries use authored poses because the generated trials are not yet retargeted.

Phase contract: normalized clip contact 0.35, recovery 0.50. PlayerAnimator maps gameplay startup/active/recovery onto those segments; gameplay owns displacement, facing and collision. The cumulative move travel curve is sampled by the router. Entry/exit stance tags refer to the last striking side; selection is deterministic by distance, recent history, then id. Root translation stays vertical.

The standalone combat animation lab from this ticket was folded into the Shader Lab's Fluid Combat mode (T-036) and removed in T-077.
