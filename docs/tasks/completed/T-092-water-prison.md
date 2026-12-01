# T-092: Water jutsu: Water Prison

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-092-water-prison`
- **Depends on:** T-086

## Goal

Build Water Prison as a finished jutsu, from gameplay through animation, visuals, sound and
tuning.

## May touch

- `game/jutsu/shapes/`: the Water Prison shape
- `game/data/jutsu/`
- `game/actors/player/player_animator.gd`
- `game/actors/enemies/`: the trapped presentation only (lift and in-place reactions)
- `art/characters/ronin_shinobi/`: cast animation source
- `game/render/vfx/`, `game/audio/`
- `game/tests/`

## Done when

- [x] **Gameplay:**
  - traps enemies in an area at the aim point (radius tunable) for 3 s;
  - uses `EnemyControl`'s trapped state, including elite ×0.5 and boss immunity, where bosses
    still take the ticks;
  - continuous damage ticks as after-effects;
  - trapped enemies can be hit and play reactions in place;
  - Might scales damage, and Reach scales the radius.
- [x] **Animation:**
  - a hand-authored cast pose on the Ronin;
  - trapped enemies float inside the spheres and play reactions in place.
- [x] **Visuals:** spheres that read as water at pixel scale, wobble on hits, and burst at the
  end.
- [x] **Sound:** cast, sphere forming, muffled hits inside the sphere, burst.
- [x] **Tuning:** cost, radius and tick damage from an arena playtest, with and without Chakra
  Flow. Record the values in Notes.
- [x] Checked in the Shader Lab and the arena.

## Notes

- **Tuning (`game/data/jutsu/water_prison.tres`, `WaterPrisonShape`):**
  - `chakra_cost = 35.0` (without Chakra Flow: ~6–8 s of taijutsu + 3/s passive recharge; with Chakra Flow on 3 Grunts: 1–2 combos + payoff cleanly fuels repeat casts without flooding the 100 bar).
  - `size = 2.6 m` base capture radius at `cast_distance = 3.2 m` (Reach scales both radius and cast distance).
  - `lifetime = 3.0 s` trap duration (weak = 3.0 s, elite = 1.5 s + 4 s immunity, boss = immune to trap).
  - Initial trapping hit: `damage = 8.0` (`Hit.HitClass.JUTSU`, stamped with active enhancement stacks); continuous ticks: `tick_damage = 4.0` every `0.5 s` (`Hit.HitClass.AFTER_EFFECT`, 6 ticks = 24.0; 32.0 total base damage, all scaled by Might; bosses still take every tick).
- **Animation & Visuals:**
  - Hand-authored Ronin `cast_release` pose in `art/characters/ronin_shinobi/water_prison_cast.py` (0.42 s gather → forward two-handed sphere clamp → hold) exported via Blender 5.3 into `game/actors/player/model/shinobi_mage.glb` (`clips=23`).
  - Trapped Grunt presentation in `game/actors/enemies/grunt.gd`: floats at `+0.55 m` with subtle bobbing while preserving in-place reaction poses and grounded contact shadow.
  - Pixel-art stepped Fresnel/bubble water sphere shader (`game/render/vfx/water_prison_sphere.gdshader`) with hit-driven wobble and expanding burst ring.
  - Audio (`game/audio/jutsu/`): `water_prison_cast.wav`, `water_prison_form.wav`, `water_prison_muffled_hit.wav`, `water_prison_burst.wav`.
- **Verification:**
  - `godot --headless --path game --import` clean.
  - Full GUT suite: 341/341 passing (8473 asserts), including `game/tests/jutsu/test_water_prison.gd` and updated `game/tests/jutsu/test_jutsu_system.gd`.
  - Arena playtest (with & without Chakra Flow: 3/3 Grunts trapped and floating, ticks dealing after-effect damage) and Shader Lab load clean.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
