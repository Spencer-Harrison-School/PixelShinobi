# T-123: Ink combat effects and Shader Lab default

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-123-ink-combat-effects`
- **Depends on:** T-122 (stacked branch, human merge pending)

## Goal

Make ink print the Shader Lab's current default method and align active blade trails, taijutsu smears, confirmed hit splats and elemental contact effects with shared ink/paper brushwork. Keep the effects grounded in existing combat timing and verify them from the third-person camera.

## May touch

- `docs/tasks/README.md`, this ticket in todo/in-progress/completed, `docs/decisions.md`
- `game/render/combat_feedback_profile.gd`, `game/render/default_combat_feedback_profile.tres`
- `game/render/shaders/ink_brush.gdshaderinc` and `.uid`
- `game/render/shaders/blade_ink_trail.gdshader`
- `game/render/shaders/taijutsu_air_force.gdshader`
- `game/render/impact_burst.gdshader`, `game/render/impact_style.gdshader`, `game/render/impact_feedback.gd`
- `game/render/vfx/blade_slash_trail.gd`, `game/render/vfx/taijutsu_air_force_vfx.gd`
- `game/render/vfx/dash_smoke.gdshader`, `game/render/vfx/dash_vfx.gd`
- `game/render/shaders/lab/attack_ink_stroke.gdshader` and `.uid`
- `game/render/shaders/lab/attack_sakuga_roundhouse.gdshader`, `game/render/shaders/lab/attack_sakuga_mae_geri.gdshader`
- `game/render/shader_lab_controller.gd`, `game/render/shader_lab.tscn`
- `game/render/vfx/combustion_explosion.gdshader`, `game/render/vfx/chakra_flow_splash.gdshader`, `game/render/vfx/overcharge_strike.gdshader`
- `game/render/vfx/combustion_vfx.gd`, `game/render/vfx/chakra_flow_vfx.gd`, `game/render/vfx/overcharge_vfx.gd`
- `game/jutsu/shapes/storm_rush_shape.gd`
- `game/actors/player/player_controller.gd`
- `game/render/ink_effects_capture.gd` and `.uid`
- `game/tests/render/test_ink_combat_effects.gd` and `.uid`
- `art/previews/T-123/` (runtime captures)

## Done when

- [x] Shader Lab starts with ink-print rendering and the newest ink stroke shader selected.
- [x] Active blade/pressure trails and style/neutral hit effects share tunable ink/paper colours and brush breakup.
- [x] Stroke irregularities remain stable per attack. Trails thin and erode with age, with native-resolution edges.
- [x] Fire/water/lightning contact effects retain their shape and colour identities with consistent ink contours.
- [x] Contact splats respect world occlusion and remain visible on the struck surface.
- [x] Gameplay hitboxes, timings, resources and targeting remain consistent.
- [x] Import, relevant regression tests, GPU captures and agent review pass in both existing scenes.
- [x] Record outcome, limits and decision proposal. Human owns merge.

## Notes

Human requested creation and implementation of this ticket on 2026-12-03 after approving the ink-print direction and third-person camera. Shared shader helpers and CombatFeedbackProfile fields carry the visual language. Smoke and dust receive the same palette through their existing systems. Full jutsu bodies and model assets retain their dedicated systems. This ticket aligns the active attack/contact effects and supporting smoke/dust discussed with the human.

The smoke/dust palette pass also uses the shared feedback resource. Smoke coverage, transformation concealment and particle lifetimes stay with their current owners.

## Implementation and review

- Shader Lab retains ink-print rendering and now selects `attack_ink_stroke.gdshader` as its default method. Its stroke preview is enabled. The Ink combat effects section exposes the shared brush toggle, dry-brush breakup and nature-accent controls.
- `CombatFeedbackProfile` owns the ink, paper and midtone palette plus brush breakup, accent strength and contact-surface offset. A shared shader include provides native-resolution contour filtering and surface-anchored dry-brush gaps.
- Blade ribbons carry persistent distance coordinates and per-vertex remaining life. Geometry thins with age and the shader erodes the tail. The attack seed stays stable during a stroke. Pressure smears use the same palette and erode instead of fading through a screen-space Bayer grid.
- Neutral hits use indigo ink with paper separation. Ordinary hand/kick effects use the paper palette. An optional presentation flag preserves colour accents for enhanced strikes and jutsu without adding effect layers. Fire/water/lightning contact effects keep distinct silhouettes and colour, with native UVs and dark contours.
- Smoke and dust use the shared palette. Ink smoke has matte three-tone shading and zero emission, with the existing particle-alpha and transformation concealment calculations intact.
- Contact feedback checks world-only camera occlusion and offsets its billboard toward the struck surface. Depth testing is enabled for hit/contact shaders. Gameplay targeting, hitboxes, damage, attack clocks and cancellations remain with their existing owners.
- Fixed the Lab contact callback replacing every style-specific splat shader with the generic burst shader. Hot reload now preserves each effect's shader identity.
- Fixed fire/water contour masks filling their late hollow cutouts. The default preview now respects the shared brush toggle. Removed time-varying random line seeds from the older sakuga previews.
- Agent `review_ink_effects` reviewed the implementation and all follow-up changes. Final review has no blocking findings and independently passed 6 focused tests / 23 assertions.

## Validation

- Import completed successfully and generated `.uid` files for the new scripts, shader and include.
- Complete GUT checkpoint passed 593/593 tests across 68 scripts. It reports five existing warnings and one deprecation. This checkpoint precedes the final colour-intent wiring.
- Final focused suite passed 6/6 tests and 23 assertions. Existing dash VFX checks passed 7/7 tests and 33 assertions. Final affected actor checks passed 29/29 tests / 260 assertions, and layered impact feedback passed 13/13 / 69.
- GPU captures ran through both existing scenes with Forward+ on RTX 4060 at 1440x810. Inspected deterministic taijutsu, blade trail, neutral hit, hand hit, kick hit, elemental contact and smoke frames in `art/previews/T-123/`. No shader compile or runtime script errors in the final capture run.

## Limits

The effect silhouettes still follow the current attack geometry and character animations. Full jutsu bodies retain their dedicated rendering systems. The GPU run reports the existing ghost-trail missing-stencil warning. Human merge of this stacked branch is pending.

Completed 2026-12-03 on `codex/T-123-ink-combat-effects`, based on T-122. Final import and diff checks passed. Human owns merge.
