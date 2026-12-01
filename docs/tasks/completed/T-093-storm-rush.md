# T-093: Lightning jutsu: Storm Rush

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-093-storm-rush`
- **Depends on:** T-086

## Goal

Build Storm Rush as a finished jutsu, from gameplay through animation, visuals, sound and
tuning.

## May touch

- `game/jutsu/shapes/`: the Storm Rush shape
- `game/data/jutsu/`
- `game/actors/player/player_animator.gd`
- `art/characters/ronin_shinobi/`: rush animation source
- `game/render/vfx/`, `game/audio/`
- `game/tests/`

## Done when

- [x] **Gameplay:**
  - uses the rush state (T-086): invulnerable, uncancellable, needs a target in range;
  - zips through up to about 6 enemies (exported), choosing the next target by a clear rule;
  - low-damage jutsu hits on contact;
  - each enemy's aftershock is an after-effect that stuns for 3 s through `EnemyControl`;
  - it ends where the last enemy was;
  - Might scales damage, and Reach scales jump range.
- [x] **Animation:** hand-authored strike poses held for one or two frames per contact, so it
  reads as a sequence of strikes, not a blur.
- [x] **Visuals:** lightning trails between targets, an aftershock strike on each enemy, and a
  stunned tell.
- [x] **Sound:** a zip per jump, a contact hit and an aftershock crack, with a rising pitch
  across the sequence.
- [x] **Tuning:** cost, target count, range and stun from an arena playtest, with and without
  Overcharge. Record the values in Notes.
- [x] Checked in the Shader Lab and the arena.

## Notes

- **Tuning (`game/data/jutsu/storm_rush.tres`, `StormRushShape`):**
  - `chakra_cost = 35.0`, `max_targets = 6`, `rush_range = 8.0 m` (scaled by Reach), `hop_duration = 0.08 s`, `contact_hold = 0.045 s` (~2–3 frames per contact).
  - Target selection rule: **nearest-unvisited-neighbor chain** (starts at nearest living enemy within `effective_range` of caster, then chains to nearest unvisited living enemy within `effective_range` of the previous target).
  - Damage & CC: `damage = 6.0` low-damage `Hit.HitClass.JUTSU` contact hit (stamped with Overcharge if active), followed after `aftershock_delay = 0.14 s` by an `Hit.HitClass.AFTER_EFFECT` aftershock (`aftershock_damage = 4.0`, scaled by Might) applying `3.0 s` stun through `EnemyControl` (weak = 3.0 s, elite = 1.5 s + 4 s immunity, boss = immune).
  - Arena playtest (5 Grunts): without Overcharge → 5/5 stunned; with Overcharge active → 5/5 stunned + 5/5 Charged (immediately boosting player to `1.40×` move cap and `1.60×` attack speed right beside the stunned enemies).
- **Animation, Visuals & Audio:**
  - Authored Ronin contact strike poses in `art/characters/ronin_shinobi/storm_rush_anim.py`, and wired `PlayerAnimator.play_rush_strike(step_index)` to snap and hold alternating strike contact frames during each `contact_hold`.
  - Violet Spark trails between hops, `overcharge_strike.gdshader` aftershock bolts, and spinning violet stunned halos.
  - Synthesized `storm_rush_zip.wav`, `storm_rush_contact.wav`, and `storm_rush_aftershock.wav` in `game/audio/jutsu/`, played with rising pitch (`+0.09` per target).
- **Verification:**
  - `godot --headless --path game --import` clean.
  - Full GUT suite: 414/414 passing (9011 asserts), including `game/tests/jutsu/test_storm_rush.gd` and updated `game/tests/jutsu/test_jutsu_system.gd`.
  - Arena (with & without Overcharge) and Shader Lab verified clean.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
