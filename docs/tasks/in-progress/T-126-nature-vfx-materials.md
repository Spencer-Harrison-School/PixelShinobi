# T-126: Nature VFX material base and per-nature hit effects

- **Owner:** claude
- **Status:** review
- **Branch:** `claude/T-126-nature-vfx-materials`
- **Depends on:** none

## Goal

One cohesive shader base for attack effects: shared noise, and a "nature material" that mixes the
Water Prison's banded, noise-broken colour (T-113) with the ink contour and dry-brush of T-123.
The same material drives four shapes (projectile surface, smear ribbon, hit burst, particles), and
each nature (Fire, Water, Lightning, plus neutral chakra) is a data resource that restyles all four.
Each nature gets a hit effect (burst + particles) built from it.

Requested by the human in conversation, 2026-12-07.

## May touch

- This ticket and `docs/tasks/README.md`; `docs/decisions.md` (a PROPOSED row)
- `game/render/shaders/vfx/**` (new shared includes and shape shaders)
- `game/render/vfx/nature_vfx*.gd`, `game/render/vfx/nature_vfx_noise.tres` (new)
- `game/data/vfx/**` (new: one style resource per nature, and the library)
- `game/render/shader_lab_vfx_library.gd` (new) and `game/render/shader_lab_controller.gd`
  (one new mode, additive)
- `game/render/impact_feedback.gd`, `game/render/combat_feedback_profile.gd`,
  `game/render/default_combat_feedback_profile.tres` (additive: nature hit layer)
- `game/actors/player/player_controller.gd` (additive: pass the nature to the contact calls)
- `game/tests/render/test_nature_vfx.gd`, `game/tests/capture_t126_nature_hits.gd` (new)
- `art/previews/T-126/**` (captures)

## Done when

- [x] Shared noise include and nature-material include exist, used by every shape shader.
- [x] Surface, smear, burst and particle shaders render from one style resource.
- [x] Fire, Water, Lightning and neutral chakra styles exist as data in `game/data/vfx/`.
- [x] Enhanced and jutsu hits spawn the nature's burst and particles; plain hits are unchanged.
- [x] Shader Lab has a "VFX library" mode showing every nature in every shape, with a capture.
- [ ] Tests pass; captures saved; human reviews the look.

## Notes

### 2026-12-07, claude

**What exists**

- `render/shaders/vfx/vfx_noise.gdshaderinc`: hash, value noise, 3-octave fbm, cells, domain
  warp, zigzag, Bayer. No `TIME` anywhere; every effect passes its own clock.
- `render/shaders/vfx/nature_material.gdshaderinc`: the shared look. A shape shader computes
  `edge` (distance into the shape) and `tone` (position on the band ramp) and calls
  `nature_shade()`. It includes `ink_brush.gdshaderinc`, so `CombatFeedbackProfile.apply_ink_style`
  and the lab's ink toggle and sliders apply to all of it.
- Shapes: `nature_surface` (any mesh; noise projected from object space, no UV seam),
  `nature_smear` (ribbon, `progress` draws then lifts the stroke), `nature_burst` (billboard hit,
  same `progress` / `seed` / `hit_direction` uniforms as the older impact shaders),
  `nature_particle` (GPUParticles3D quads that stretch along their travel and cool down the ramp).
- `NatureVfxStyle` (data, `data/vfx/*.tres`) + `NatureVfxLibrary` (`data/vfx/library.tres`) +
  `NatureVfx` (material factory, `spawn_hit_particles`, `ribbon_mesh`).
- `ImpactFeedback`: a hit with `ELEMENTAL` and the new `NATURE` key spawns the nature's burst and
  particles in place of the ink splat or style pulse. Toggles on `CombatFeedbackProfile`:
  `nature_hit_vfx_enabled`, `nature_hit_particles_enabled`.
- Shader Lab: model mode "VFX library · nature materials" with a VFX LIBRARY fold (heavy,
  particles, pause, scrub, reload styles). `--capture-vfx --capture-dir=<dir>` saves stills.

**To make a new effect from it:** pick a shape shader, get its material from `NatureVfx`
(`surface_material`, `smear_material`, `burst_material`, `particle_material`) with the nature's
style from the library, and drive `time_sec` or `progress` from the effect's own clock.

**Checked**

- GUT: 607 tests pass (9 new in `tests/render/test_nature_vfx.gd`). The "cast a freed object"
  script errors in the log come from `storm_rush_shape.gd:255` and are on `main` too.
- Captures in `art/previews/T-126/`: the lab gallery at four beats plus live particles, and the
  three nature hits (light and heavy) spawned through the player's real feedback in the lab game
  view and the arena, Forward+.

**Not done / open**

- Not checked in live play: the arena capture freezes enemies and calls the feedback directly.
- The look was only checked in the default ink-print profile, not at the 640x360 pixel preset.
- Existing effects still use their own shaders: blade trail, air force, Combustion / Chakra Flow /
  Overcharge payoffs, the three jutsu. Moving each onto the nature material is follow-up work, one
  ticket per ability.
- Plain (un-enhanced) hits keep the T-123 ink splat. The neutral chakra style is ready if the
  human wants those on the same base.
- Stone and Gale fall back to the chakra style.
- Numbers in `data/vfx/*.tres` are first-pass; the human tunes them.