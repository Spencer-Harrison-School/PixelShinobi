# T-039: Tie character movement facing to left stick / WASD

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-039-movement-facing`
- **Depends on:** none

## Goal

Update `PlayerController` so the character's visual facing follows movement direction (left stick / WASD) during locomotion, idle, dash, and weaving, while keeping right stick / mouse dedicated to aiming taijutsu strikes and jutsu casts.

## May touch

- `game/actors/player/player_controller.gd`
- `game/render/shader_lab_combat_preview.gd`
- `game/debug/combat_animation_lab.gd`
- `game/tests/actors/test_player_combat.gd`
- `docs/tasks/todo/T-039-movement-facing.md`, `docs/tasks/README.md`

## Done when

- [x] Moving with the left stick or WASD rotates the character visual to face the movement direction (`heading`) and retains that last movement facing when returning to idle.
- [x] Right stick / mouse movement updates `aim` without rotating the character visual while in `MOVE`, `WEAVE`, `TWIN_WEAVE`, or `DASH`.
- [x] Taijutsu attacks (`State.ATTACK`) still aim along `aim` (`_strike_aim`) and snap visual facing to `_strike_aim` for the duration of the strike, returning to movement facing once back in `MOVE`.
- [x] Prepared jutsu casts still fire along `aim` (right stick / mouse), independent of movement facing.
- [x] Dashing faces the dash direction (active movement heading, or current movement facing when idle).
- [x] Twin weave (rooted) does not overwrite movement facing from left-stick sign flicks.
- [x] Shader lab combat preview and combat animation lab initialize `player.facing` alongside `player.aim`.
- [x] Unit tests in `game/tests/actors/test_player_combat.gd` cover movement facing, idle retention, independent aim, attack strike facing, dash facing, and twin-weave lock.
- [x] Full GUT suite passes headless.

## Notes

- 2026-11-28: Created per human request to tie character movement facing to the left stick (and WASD) while keeping the right stick (and mouse) for aiming attacks and jutsu.
- 2026-11-28: Added `facing: Vector3` and `_visual_facing()` to `PlayerController`; updated locomotion (`MOVE`/`WEAVE`) and dash to orient along movement direction while preserving `aim`/`_strike_aim` for taijutsu attacks and prepared jutsu casts. Synced `player.facing` in `ShaderLabCombatPreview` and `CombatAnimationLab`. Added 5 GUT tests in `test_player_combat.gd`; full suite passed (157/157).
- 2026-11-28: Committed and merged into `main` per human instruction.
