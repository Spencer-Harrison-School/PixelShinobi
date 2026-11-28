# T-028: Sakuga Mae Geri Charged Heavy Animation & Physical Motion-Smear Shader

- **Owner:** gemini
- **Status:** done
- **Depends on:** T-018, T-027
- **Branch:** `gemini/T-028-sakuga-charged-kick`

## Goal

Upgrade the Shinobi Mage's `charged_heavy` animation in `art/characters/shinobi/rig_and_animate.py` into a grounded, explosive **sakuga Mae Geri front kick** (low stance -> compressed anticipation -> tight knee-chamber -> explosive 2-frame linear snap -> peak impact hold -> crisp re-chamber & weight-absorbing plant -> settle, with delayed scarf/poncho secondary motion), rebuild `game/actors/player/model/shinobi_mage.glb` with Blender 5.3, and add a pure-physical hot-reloadable sakuga motion-smear & directional speed-lines shader (`attack_sakuga_mae_geri.gdshader`) + subtle peak-impact camera jolt and grounded foot-dust puffs to the Shader Lab.

## Scope & Files

- `art/characters/shinobi/rig_and_animate.py`, `art/characters/shinobi/animation_manifest.json`
- `game/actors/player/model/shinobi_mage.glb` (rebuilt via Blender 5.3)
- `game/render/shaders/lab/attack_sakuga_mae_geri.gdshader`
- `game/render/shader_lab_controller.gd` (linear thrust smear mesh for `charged_heavy`, grounded foot dust burst, subtle peak-impact camera jolt, and Mae Geri preview preset)

## Done when

1. `charged_heavy` displays all 7 sakuga Mae Geri choreography beats cleanly with grounded footwork and delayed scarf/poncho follow-through.
2. Blender 5.3 rebuild and `preview_animations.gd --validate` pass with all 15 clips, 29 bones, and 12 material slots intact.
3. Forward+ multi-frame contact captures confirm crisp anticipation, knee-chamber, peak Mae Geri extension with physical speed lines/smear & foot dust, and recovery.
4. All GUT tests pass cleanly.

## Notes

- 2026-11-27: Authored 7-beat sakuga `charged_heavy_mae_geri()` in `art/characters/shinobi/rig_and_animate.py` (low combat stance -> deep anticipation compression -> high knee-chamber -> 2-frame explosive linear Mae Geri snap -> peak impact hold with delayed scarf/poncho whip -> crisp re-chamber -> grounded momentum-absorbing foot plant -> smooth settle).
- 2026-11-27: Rebuilt `game/actors/player/model/shinobi_mage.glb` with Blender 5.3, reimported in Godot 4.7.2, validated (`preview_animations.gd --validate`: 0 failures), added pure-physical `attack_sakuga_mae_geri.gdshader` + linear smear mesh + grounded foot dust + subtle peak-impact camera jolt + live GLB animation hot-reload (`GLTFDocument`) in `ShaderLabController`.
- 2026-11-27: Verified 102/102 GUT tests passing and visually inspected all 5 key sakuga pose captures.
