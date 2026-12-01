# T-106: v0.5 Combat, HUD & Shader Lab Cohesion Pass

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-106-v05-cohesion-pass`
- **Depends on:** T-080..T-104

## Goal

Bring the v0.5 combat systems, ninja tools, enhancements, jutsu, Arena HUD, and Shader Lab together into a cohesive whole by fixing cross-system state seams, unifying hit feedback/audio, surfacing full v0.5 loadout and combat state in the HUD, and removing broken v0.4 leftovers.

## May touch

- `game/actors/player/` (`player_controller.gd`, `player_animator.gd`)
- `game/actors/enemies/` (`grunt.gd`, `training_dummy.gd`)
- `game/actors/tools/rig/` (`kunai.tres`, `shuriken.tres`)
- `game/core/combat/` (`tool_ammo.gd`, `chakra_flow_behaviour.gd`, `overcharge_behaviour.gd`)
- `game/core/data/` (`ninja_tool_def.gd`)
- `game/jutsu/shapes/` (`furnace_breath_shape.gd`, `water_prison_shape.gd`, `storm_rush_shape.gd`)
- `game/data/` (`jutsu/`, `taijutsu/`, `tools/`)
- `game/rooms/arena_main.gd`
- `game/ui/` (`combat_hud.gd`, `sage_scroll_widget.gd`, `visual_settings_panel.gd`)
- `game/render/` (`shader_lab_controller.gd`, `shader_lab_combat_preview.gd`, `run_picker.gd`)
- `game/tests/`
- `docs/tasks/`

## Done when

- [x] Combat state seams fixed: wire steering drops in `HIT_STUN`/`WEAVE`/`CHANNEL`/`RUSH`; giant shuriken catch only draws/plays in `State.MOVE`; `cast_jutsu_slot()` validates chakra/shape before cancelling attack recovery; `_on_weave_started()` preserves light chain and clears hit-stop/slash VFX; tools stow cleanly on cast start, Storm Rush, hit-stun, and death.
- [x] Unified hit feedback & audio: `ImpactFeedback` + hit stop wired for Furnace Breath, Water Prison, Storm Rush, tool projectiles (with hit SFX + `FAMILY = &"tool"`), and Chakra Flow / Overcharge stack-3 payoffs; `FurnaceBreathShape` `END_SFX` plays without being cut off; duplicate `StackPips` `Label3D` suppressed on real enemies when 3D nature pip VFX are active.
- [x] Arena & HUD cohesion: v0.5 jutsu have sumi-e icons and non-truncated names in `SageScrollWidget`; `CombatHUD` shows active Taijutsu Style (`style_changed` signal), tool ammo/Twin Spin recharge progress & timer, and power-word recipes (`Might`, `Reach`); `Tab` cycles only v0.5 natures in Arena; 4 px drawer overlap fixed and `B`/`Escape` closes drawer.
- [x] Shader Lab & data cleanup: `RunPicker` uses signals instead of per-frame polling (on top of T-107's Lab usability overhaul); `wind_step.tres`/`gentle_palm.tres` `chakra_flow` aligned to 5.0; `kunai.tres`/`shuriken.tres` `contact_family = &"tool"` and unused `wire_piece` cleared.
- [x] Regression tests added (`game/tests/core/test_v05_cohesion.gd`) and full GUT suite passes (479/479, 9,557 asserts).

## Notes

- Opened after auditing `main` post-T-096..T-104 merge; rebased onto `main` after T-107 landed.
- 2026-11-30 (gemini): ready for review. 479/479 GUT tests pass.
