# T-086: Jutsu system scaffolding

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-086-jutsu-system`
- **Depends on:** T-081, T-084

## Goal

Get the jutsu pipeline ready for v0.5's nature jutsu:
- casts use up and apply power words;
- the loadout comes from the nature;
- the player has the channel and rush states the jutsu need;
- Wall and Martial Infusion leave the loadout.

The jutsu themselves are T-091, T-092 and T-093.

## May touch

- `game/core/weave/jutsu_cast.gd`, `game/core/data/jutsu_def.gd`, `game/core/data/nature.gd`
- `game/jutsu/spawner/`
- `game/data/jutsu/`, `game/data/natures/`
- `game/actors/player/player_controller.gd`, `player_animator.gd`: the new states and their
  animation hooks
- `game/tests/`

## Done when

- [x] **Power words:**
  - `JutsuCast` carries the power words used up by the cast (T-084);
  - it exposes `damage_scale()` and `range_scale()`, which shapes read;
  - Might and Reach work on any shape without shape-specific code.
- [x] **Loadout:** each `Nature` names its jutsu, and the player's slot 1 comes from the
  nature. Wall and Martial Infusion leave the loadout; their data stays.
- [x] **Channel state** (for Furnace Breath):
  - the player walks; facing turns at a capped rate set by the jutsu;
  - no attacking or weaving;
  - the dash or a hit-stun ends it.
- [x] **Rush state** (for Storm Rush):
  - invulnerable and uncancellable;
  - the shape drives the player's position;
  - a cast needs a target in range, or the press does nothing and spends no chakra.
- [x] **Hit classes:** jutsu hits are built with the jutsu hit class and an attack instance id
  per cast.
- [x] **Animation hooks:** cast start, channel loop and rush hooks on `PlayerAnimator`, with
  placeholder clips.
- [x] **Proof:** placeholder test shapes for instant, channel and rush. Tests cover:
  - power-word scaling and use-up;
  - each state's cancel rules (combat-model §5);
  - rush invulnerability;
  - the no-target rule.
- [x] Tests pass headless; checked in the Shader Lab.

## Outcome

- Extended `JutsuCast` with `apply_power_words()`, `damage_scale()`, `range_scale()`, `scaled_damage()`, `scaled_range()`, and `make_hit()` (always `Hit.HitClass.JUTSU` + `cast.attack_id`).
- Extended `JutsuDef` with `CastMode { INSTANT, CHANNEL, RUSH }` and channel/rush tuning fields, and `Nature` with `jutsu: JutsuDef`.
- Added placeholder v0.5 jutsu `.tres` (`furnace_breath.tres`, `water_prison.tres`, `storm_rush.tres`) linked from `ember.tres`, `tide.tres`, `spark.tres`, plus placeholder shapes in `game/jutsu/spawner/`. Wall and Martial Infusion left the default loadout while keeping their `.tres` data.
- Added `State.CHANNEL` and `State.RUSH` to `PlayerController` with combat-model §5 cancel, invulnerability, and no-target rules, plus `play_cast_start()`, `play_channel_loop()`, and `play_rush()` on `PlayerAnimator`.
- Added `game/tests/jutsu/test_jutsu_system.gd` and updated v0.4 loadout expectations in existing tests. Full headless GUT suite passes: **320/320 tests** (including all 19 Shader Lab tests).
