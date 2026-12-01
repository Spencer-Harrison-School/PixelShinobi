# T-080: v0.5 controls, light chain and run picker

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-080-v05-controls-and-chain`
- **Depends on:** none (design v0.5 §1–§2)

## Goal

Move the player onto the v0.5 control scheme:
- left-stick aim;
- no heavy attack, twin weave or right-stick aim;
- Y, B and LT free for ninja tools.

Make the light chain keep its place through tool moves and the dash. Add a way to pick nature,
style and tool in the Shader Lab and the arena, so every later round 1 ticket can be tested.

## May touch

User approved scope freedom on 2026-11-30. Necessary additional dependencies: `game/core/weave/weave_input.gd`, `game/core/audio/adaptive_music_player.gd`, control legends and input map.

- `game/core/input/`
- `game/actors/player/player_controller.gd`, `player_animator.gd`, `player.tscn`
- `game/core/combat/taijutsu_selector.gd`, `taijutsu_router.gd`
- `game/core/data/taijutsu_style.gd`, `taijutsu_move.gd`
- `game/data/taijutsu/`
- `game/core/data/nature.gd` and `game/data/natures/`: display names only
- `game/render/` Shader Lab panels, and `game/ui/visual_settings_panel.*` (the F2 panel) for
  the picker
- `game/tests/`

## Done when

- [x] **Aim:**
  - Strikes go along the left stick, or facing when the stick is released.
  - An attack's direction commits at its start.
  - The right stick no longer aims.
  - Aim assist still works from the left-stick direction.
- [x] **Heavy removed:** the heavy input and the heavy moves are gone from both styles' data.
  Wind Step's mae geri and Gentle Palm's charged palm can stay as clips, unused.
- [x] **Twin weave removed:**
  - The `TWIN_WEAVE` state is gone.
  - The LT + RT input is gone.
  - The empowered tier is no longer reachable.
  - `TimeScaleChannel` stays (hit stop uses it).
- [x] **Input actions** exist for tool link (Y), tool throw (B) and wire (hold LT). They do
  nothing yet but are readable by T-082 and T-083. Keyboard and mouse get provisional bindings.
- [x] **Light chain:**
  - An explicit chain position advances on X.
  - It is held through tool-move hooks and the dash.
  - It resets after an idle time (exported, default 0.8 s, counted only in Move; see
    `docs/tech/combat-model.md` §5) or after light 3.
  - Covered by unit tests.
- [x] **Run picker:** choose nature (shown as Fire, Water and Lightning; code names stay), style
  and tool, in both the Shader Lab and the arena.
- [ ] Tests pass headless; checked in the Shader Lab and the arena on a controller.

## Notes

- **T-065** (aim assist) is in review and was built around right-stick aim. Coordinate in that
  ticket before changing the aim source.
- Don't rename Ember, Tide or Spark in code here; that's a separate decision.

## Scope check (Codex, 2026-11-30)

Initial scope check (resolved by user approval): paused under AGENTS.md workflow rule 3: removing LT + RT twin-weave input requires editing `game/core/weave/weave_input.gd`, which is missing from May touch. This file owns trigger sampling, twin-state transitions, left-hand sign collection and emitted weave mode. Request adding this specific file to scope before implementation. No gameplay files changed yet.

Isolated worktree: `C:/Users/Spenc/Projects/PixelMages-T-080`. T-065 aim-assist implementation is already merged into main; preserve its assist and magnetism rules while switching the requested direction to left-stick/facing. Controller verification remains required.


## Review and hand-over (claude, 2026-11-30)

Codex ran out of tokens before committing. The human asked Claude to finish and merge it.

Review against the ticket and `docs/tech/combat-model.md` §5 found two gaps, now fixed:
- **The chain's idle window ticked from the X press, including during the attack.** Light 1
  and 2 take about 0.47 s, so only ~0.33 s was left after the move ended. Now:
  - `PlayerController` only advances the chain clock in Move;
  - `_set_state(MOVE)` restarts the window through the new
    `TaijutsuRouter.restart_chain_idle()`.
- **Casting a jutsu out of attack recovery reset the chain.** It now cancels with
  `cancel_all(true)`, so the chain keeps its place.

Added player tests:
- `test_chain_idle_window_counts_only_after_the_move_ends`
- `test_chain_resets_after_the_idle_window_in_move`
- `test_jutsu_cast_from_recovery_keeps_chain_place`

Renamed the router-level timeout test to `test_router_idle_timeout_resets_the_chain`.

Headless GUT: 285/285 passing.

Notes for later:
- `game/core/audio/adaptive_music_player.gd` was edited outside May touch. It had to stop
  referencing `TWIN_WEAVE`; twin-weave intensity is now always off.
- Twin-weave leftovers for cleanup:
  - `PlayerController.twin_weave_rate()` returns 1.0;
  - `time_scale_channel.clear(&"twin_weave")` calls;
  - `CombatFeedbackProfile`'s twin-weave fields;
  - `WeaveResult.Mode.TWIN`.
- Mouse aim is removed. Keyboard players strike and cast along their WASD facing (keyboard and
  mouse are open in design §11).

Still open: **the controller check in the Shader Lab and the arena** (the human). Kept in review
for that, like T-065.

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
