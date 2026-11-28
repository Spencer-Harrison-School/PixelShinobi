# T-029: Wind Step Sakuga Light Combo (Mawashi Geri R/L + 360° Ushiro Mawashi Geri)

- **Owner:** gemini
- **Status:** done
- **Depends on:** T-017, T-018, T-027, T-028
- **Branch:** `gemini/T-029-wind-step-sakuga-light-combo`

## Goal

Author hand-crafted sakuga Wind Step light-combo kick animations in `art/characters/shinobi/rig_and_animate.py` and rebuild `game/actors/player/model/shinobi_mage.glb`:
- `light_1`: Explosive **Right-Leg Mawashi Geri** (roundhouse kick) with rotational anticipation, sideways knee-chamber, 2-frame whip extension, impact pose, delayed cloth follow-through, and recovery.
- `light_2`: Explosive **Left-Leg Mawashi Geri** designed for intelligent rotational transition out of `light_1`'s follow-through momentum.
- `light_3`: Explosive **360° Ushiro Mawashi Geri** (spinning reverse roundhouse kick) with backward rotation revealing the back, compact tuck, asymmetric angular acceleration into a wide heel-led reverse sweep, impact pose, delayed trailing cloth rotation, and grounded deceleration.

Add a pure-physical hand-drawn curved motion smear & speed-lines shader (`attack_sakuga_roundhouse.gdshader`), intelligent combo crossfade blending in `PlayerAnimator` and `ShaderLabController`, circular/directional foot dust, and subtle peak-impact camera jolts.

## Scope & Files

- `art/characters/shinobi/rig_and_animate.py`, `art/characters/shinobi/animation_manifest.json`
- `game/actors/player/model/shinobi_mage.glb` (rebuilt via Blender 5.3)
- `game/actors/player/player_animator.gd` (intelligent combo transition blending for `light_1 -> light_2 -> light_3`)
- `game/render/shaders/lab/attack_sakuga_roundhouse.gdshader`
- `game/render/shader_lab_controller.gd` (`Wind Step X-X-X` showcase preset, intelligent combo chaining, 360° dust ring, curved smear orientation, and live GLB hot-reload)

## Done when

1. `light_1`, `light_2`, and `light_3` display crisp sakuga Mawashi Geri (R), Mawashi Geri (L), and 360° Ushiro Mawashi Geri choreography with grounded balance and delayed scarf/poncho rotation.
2. `light_1 -> light_2 -> light_3` chains intelligently with continuous rotational momentum in both `PlayerAnimator` and `ShaderLabController`.
3. Blender 5.3 export + `preview_animations.gd --validate` pass with 0 failures, all GUT tests pass, and Forward+ multi-frame captures verify all three kicks.

## Notes

- 2026-11-27: Authored sakuga `mawashi_geri("R")` (`light_1`), chain-entry `mawashi_geri("L")` (`light_2`), and asymmetric 360° `ushiro_mawashi_geri()` (`light_3`) with quaternion hemisphere continuity in `art/characters/shinobi/rig_and_animate.py`.
- 2026-11-27: Rebuilt `game/actors/player/model/shinobi_mage.glb` with Blender 5.3, reimported in Godot 4.7.2, validated (`preview_animations.gd --validate`: 0 failures).
- 2026-11-27: Added intelligent rotational combo blending (`light_1 -> light_2 -> light_3`) to `PlayerAnimator` and `ShaderLabController`, created pure-physical hand-drawn curved smear shader `attack_sakuga_roundhouse.gdshader`, added 360° circular dust ring & peak-impact camera jolts, and visually verified all three kicks plus 102/102 GUT tests passing.
