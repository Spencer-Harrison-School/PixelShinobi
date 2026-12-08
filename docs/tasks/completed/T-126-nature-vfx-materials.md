# T-126: Nature VFX material base and per-nature hit effects

- **Owner:** claude
- **Status:** done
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
- `game/render/shinobi_nature_renderer.gd`, `game/render/visual_style_profile.gd`,
  `game/render/ink_print_visual_style_profile.tres`, `game/render/soft_cel_visual_style_profile.tres`
  (added 2026-12-07 at the human's request: the model must show its nature)
- `game/tests/render/test_ronin_natures.gd`, `game/tests/capture_t126_nature_player.gd`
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
- (Superseded: Gale and Stone got their own styles in the refinement below.)
- Numbers in `data/vfx/*.tres` are first-pass; the human tunes them.

### 2026-12-07, claude: refinement pass (human feedback)

The human asked for a stronger theme per nature and a higher standard of animation, then for
blobbier water, more flow lines on wind, and a little more volume on fire.

**What changed**

- `nature_burst` is now a layered animation on one quad: impact glint (disc plus four-point
  flare), a body with squash-and-stretch and overshoot, a shock ring, streaks that detach and fly,
  flecks, noise tearing with colour drift, and a hand-drawn "boil" frame rate. New controls:
  `lift` and `heat` (flame shape, hot heart), `swirl` (winds lobes and streaks into a pinwheel),
  `fleck_size` and `blob` (flecks melt into the body like drops), `fan`, `shock_flatten`,
  `streak_jag`, `flicker`.
- Hit extras, each with a toggle on `CombatFeedbackProfile`: `nature_shockwave` (bends the scene
  behind the hit; `nature_hit_shockwave_enabled`) and a short OmniLight flash in the nature's
  colour (`nature_hit_light_enabled`). The shockwave copies the screen, so it must draw before the
  burst: `NatureVfx.attach_shockwave` sets its priority one below the burst's.
- Particles are layered: `NatureVfxStyle.particle_layers` holds `NatureVfxParticleLayer`
  resources, one emitter each (the old single `particle_*` fields are gone).
- Themes in `data/vfx/*.tres`: chakra is an impact star with speed lines; fire is a full crown of
  flame that climbs and burns down to dark red, with sparks and rising embers; water is a round
  glob whose drops stay joined by necks before they pinch off, over a flat ripple; lightning is a
  flare and a small core with jagged flickering bolts and popping static; wind (new `gale.tres`,
  added to the library) is a small spinning core and a pinwheel of long curved flow lines; earth
  (new `stone.tres`, added at the human's request so every element has a style) is a squat
  block with flat-ended lumps that lands with no bounce and crumbles into pieces, with tumbling
  rock chunks and swelling dust puffs. The first earth pass used lightning's vein noise, spikes
  and jagged streaks and read as "brown lightning" (human feedback), so earth now has its own
  pieces: noise kind `CHUNKS`, burst `blocky`, particle shapes `CHUNK` and `PUFF`, and no streaks.

**Checked**

- GUT: 607 tests pass. `test_nature_vfx.gd` covers the layers, the shockwave draw order, the
  light, and the new toggles.
- Captures re-taken: gallery beats `01_glint` to `06_last` and `07_particles`, plus the five
  nature hits (light and heavy) through the player's feedback in the lab and the arena.

**Not done / open**

- Still not checked in live play or at the 640x360 pixel preset.
- Gale and Stone are stub natures in the game, so their hits can only be seen in the lab gallery
  and the capture script for now.
- The shockwave reads the screen texture; cost on low-end hardware was not measured.

### 2026-12-07, claude: model colour and effects follow the nature (human request)

The human asked that the model be coloured by its nature and that the matching effects play.
Two faults, both fixed:

- **Every nature looked the same on the model.** Since T-121 / T-122 the rendering profiles
  (ink print, soft cel) carry `costume_colors`, and `ShinobiNatureRenderer` used them in place
  of the nature's palette on every slot, so the T-111 transformation changed nothing visible.
  New `VisualStyleProfile.costume_nature_strength` (0 = pigments only, the old behaviour; 1 = the
  nature's palette as authored); both profiles are set to 0.85, so the print look still mutes the
  costume a little. The plain look is untouched. `costume_glow_scale` is unchanged, so markings
  still do not glow under ink print.
- **Wind and Earth recoloured the model but played the plain ink splat.** Hits were elemental
  only when an enhancement payoff (`EnhancementDef`) existed, which Wind and Earth do not have.
  New `PlayerController.strikes_carry_nature()` uses the same condition as the transformation
  (the enhancement word is active) for melee and tool hits.

**Checked**

- GUT: 609 tests pass. New: `test_model_colours_and_hit_effects_follow_the_active_nature_together`
  (all five natures, word on and off) and `test_style_profile_pigments_do_not_hide_the_nature_palette`.
- `art/previews/T-126/player_<nature>.png`: the player in the arena wearing each nature with its
  heavy hit, default profile (`tests/capture_t126_nature_player.gd`).

**Not done / open**

- 0.85 is a first guess; the authored palettes are dark, so the coats differ less than the
  scarf, trim and markings do. The human tunes it in the two profile files.
- Wind and Earth are still not in the arena run picker (`RunPicker.NATURES`); they have a word
  but no jutsu and no stack payoff. They can be picked in the Shader Lab.
- The capture triggers the word and the hit from script; not played by hand.

2026-12-08 merge. The human approved it and asked for the merge to `main`. No second agent reviewed it first (AGENTS.md workflow step 6); the human waived that by asking. Rebased onto `main` after T-128 to T-130 landed. Full suite on the merged result: 635 of 637; the two failures (`test_enemy_telegraphs` arena wave, `test_shared_movement` dash onto a low platform) fail the same way on `main` without this work.
