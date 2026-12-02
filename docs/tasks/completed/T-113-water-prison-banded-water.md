# T-113: Water Prison banded water shader

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-113-water-prison-banded-water`
- **Depends on:** T-092

## Goal

Replace the Water Prison sphere's look with the human-supplied banded water shader: view-facing color bands broken up by scrolling noise, additive and unshaded, with noise-driven surface waves. Keep T-092's hit wobble and burst behavior. Follow-up request: replace the flat blue area ring with a toroid of water that rises from the ground (anticipation) and snaps inward. The snap triggers the water balls, which pop in.

## May touch

- `game/render/vfx/` (new shader and noise textures; remove `water_prison_sphere.gdshader`)
- `game/jutsu/shapes/water_prison_shape.gd` (look, the cast sequence, and capture timing)
- `game/tests/` and generated `.uid` files
- This ticket and `docs/tasks/README.md`

## Done when

- [x] Water Prison spheres use the banded water shader, with seamless wave and surface noise textures as resources.
- [x] Hit wobble and the dimmer untrapped sphere still work, and the shader runs on the jutsu's own clock (Shader Lab pause and speed apply).
- [x] Look and sequence settings are exported on the shape.
- [x] A water toroid rises and swells, then snaps inward. The snap captures (trap, initial hit, form sound, center splash), and each ball pops in with an overshoot. The trap and damage ticks count from the snap. Setting rise and snap to 0 restores capture at cast.
- [x] Tests cover the material setup. Full GUT and import pass. Shader Lab and arena captures are provided.

## Notes

- Requested by the human on 2026-12-01.

## Outcome (claude, 2026-12-01)

- **Shader:** `render/vfx/water_prison_banded.gdshader` is the pasted shader, with four changes:
  - `time_sec` (the prison's clock) replaces `TIME`, so Shader Lab pause and speed apply.
  - It keeps T-092's `wobble` hit jolt.
  - `alpha_scale` fades the additive result.
  - Wave and noise heights are scaled down for the ~0.9 m sphere (0.06 and 0.08 m instead of 0.5).
- **Noise and look settings:** the noise comes from two seamless `NoiseTexture2D` resources (`water_prison_wave_noise.tres`, `water_prison_surface_noise.tres`). The shape exports the shader, both textures, `water_brightness` and `untrapped_fade`. The old `water_prison_sphere.gdshader` is removed.
- **Cast sequence:** the toroid uses the same shader. It rises from -0.35 m to 0.45 m over `rise_time` (0.2 s) and swells 10% past the trap radius. It then snaps inward over `snap_time` (0.08 s), accelerating and pinching upward. **The snap is the capture:** trap, initial JUTSU hit, form sound, and a splash ring at the center. Balls pop with a back-ease overshoot (`pop_time` 0.16 s, `pop_overshoot` 2.2). The 3 s trap and the ticks count from the snap.
  - **Gameplay change (intended):** the trap now lands about 0.28 s after cast, on the snap, instead of instantly. Enemies are captured if they stand inside the radius at the snap. Setting both times to 0 restores capture at cast.
- **Bug fix:** `_step_spheres`, `_deliver_damage_tick` and `_on_tracked_enemy_hit` cast tracked enemies to `Node3D` before checking validity. That raised the "Trying to cast a freed object" errors seen in every full GUT run on `main`. `_live_enemy()` now checks first, and those errors are gone.
- **Tests:** `tests/jutsu/test_water_prison_look.gd` (7 tests: material, seamless noise, wobble and clock, rise/swell/snap/capture, pop overshoot, zero-delay capture). The T-092 tests and the jutsu-system test now step through `capture_delay()`. Full GUT passes 531/531 and the import is clean.
- **Captures:** `tests/capture_t113_water_prison.gd` steps the prison clock by hand. Output is in `C:/Users/Spenc/Projects/PixelMages-T113-captures`; `*_sequence.png` are rise → swelled → snap → pop → settled filmstrips. In the Lab the two sparring partners stand almost on top of each other, so their additive balls stack to near-white.
- **Needs:** independent review, and the human's feel check on the 0.28 s capture delay.

## Closeout (2026-12-02)

- Merged to `main` on 2026-12-01 (`5e5546d`). The human has signed off, including the 0.28 s capture delay on the snap.
