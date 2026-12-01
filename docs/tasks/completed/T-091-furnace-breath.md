# T-091: Fire jutsu: Furnace Breath

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-091-furnace-breath`
- **Depends on:** T-086

## Goal

Build Furnace Breath as a finished jutsu, from gameplay through animation, visuals, sound and
tuning.

## May touch

- `game/jutsu/shapes/`: the Furnace Breath shape
- `game/data/jutsu/`
- `game/actors/player/player_animator.gd`
- `art/characters/ronin_shinobi/`: breath animation source
- `game/render/vfx/`, `game/audio/`
- `game/tests/`

## Done when

- [x] **Gameplay:**
  - a 3 s flame stream from the character's front, using the channel state (T-086): the player
    walks, facing turns at a slowed rate;
  - ticks at a re-hit interval (about 10/s) as jutsu hits with stun-class reactions, so weak
    enemies are stunlocked;
  - high total damage;
  - Might scales damage, and Reach scales length and width;
  - the dash or a hit-stun ends it.
- [x] **Animation:**
  - a hand-authored cast start, breath loop and end on the Ronin, layered so the legs keep
    walking;
  - it reads at game zoom.
- [x] **Visuals:** a stream that reads as one continuous flow at pixel scale, bends with the
  turn, and lights the ground.
- [x] **Sound:** cast start, a sustained roar loop, and the end.
- [x] **Tuning:** cost, damage, turn rate, length and width from an arena playtest, with and
  without Combustion. Record the values in Notes.
- [x] Checked in the Shader Lab and the arena.

## Notes

- **Tuning (`game/data/jutsu/furnace_breath.tres`, `FurnaceBreathShape`):**
  - `chakra_cost = 35.0`, `channel_duration = 3.0 s`, `channel_turn_rate = 2.0 rad/s`, `channel_move_scale = 0.65`.
  - Stream geometry: `size = 5.2 m` length, `stream_width = 1.5 m` width (both scaled by Reach), 9-segment bending flame spine (`spine_bend_rate = 10.0`) with dynamic ground `OmniLight3D`.
  - Damage: `rehit_interval = 0.1 s` (10/s), `damage = 3.5` per tick (`Hit.HitClass.JUTSU`, `Hit.Reaction.STUN`), `~35 dmg/s` (`~105` total base over 3 s, scaled by Might).
  - Arena playtest (1.0 s stream on 2 Grunts): `35.0` dmg without Combustion; `104.0` dmg with Combustion active (4 small + 2 large explosions paced cleanly by the 0.25 s enhancement-hit gate).
- **Animation & Audio:**
  - Authored Ronin start/loop/end breath source in `art/characters/ronin_shinobi/furnace_breath_anim.py`.
  - `PlayerAnimator.play_channel_loop()` layers the breath pose onto `_upper_body_bones` while driving `run`/`idle` on the legs from ground velocity.
  - Synthesized `furnace_breath_start.wav`, seamless looping `furnace_breath_loop.wav`, and `furnace_breath_end.wav` in `game/audio/jutsu/`.
- **Verification:**
  - `godot --headless --path game --import` clean.
  - Full GUT suite: 367/367 passing (8665 asserts), including `game/tests/jutsu/test_furnace_breath.gd` and updated `game/tests/jutsu/test_jutsu_system.gd`.
  - Arena (with & without Combustion) and Shader Lab verified clean.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
