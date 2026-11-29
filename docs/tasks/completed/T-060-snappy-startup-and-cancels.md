# T-060: Snappy attack startup, defensive cancels and input priority

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-060-snappy-startup-and-cancels`
- **Depends on:** T-038

## Goal

Make every input feel like it registers right away, without removing attack commitment. This
comes from the Dreamscaper combat talk (Ian Caffino, summarised by the human on 2026-11-29).
On a distant top-down camera, players expect snappy response. So attacks jump straight into
their anticipation pose with no blend. Defence (dash) can break out of almost anything. Attacks
keep their startup and recovery, so offence still has to be deliberate.

## What we have now

- Wind Step moves blend in over `blend_time = 0.1` (capped to 75% of startup in
  `PlayerAnimator.play_move`).
- `TaijutsuRouter.can_dash_cancel()` allows dash only from idle or recovery, not from startup
  or active frames.
- One-slot buffer, 0.3 s, where mashing overwrites instead of queueing. This matches the talk.
- Movement acceleration is 35 at a speed of 6, so about 0.17 s to full speed.

## May touch

- `game/core/combat/taijutsu_router.gd`, `game/core/data/taijutsu_move.gd`, `taijutsu_style.gd`
- `game/data/taijutsu/*.tres`
- `game/actors/player/player_animator.gd`, `player_controller.gd`
- `game/render/` (lab toggles only)
- `game/tests/`
- `docs/tasks/todo/T-060-snappy-startup-and-cancels.md`, `docs/tasks/README.md`

## Explicit Input Priority

Resolved top-to-bottom in `PlayerController._poll_combat_inputs()` and `_tick_hit_stop()`:

1. **Lockouts (uninterruptible):** `DEAD` > `HIT_STUN` — blocks dash, weave, cast, and melee attacks.
2. **Defensive cancel:** `DASH` (when off cooldown) — beats cast, active `WEAVE` / `TWIN_WEAVE`, light, and heavy. Cancels attack `STARTUP`, `ACTIVE`, `RECOVERY`, and active hit-stop freeze. Dashing out of `STARTUP` cancels before `ACTIVE`, clears the attack buffer, and deals zero damage.
3. **Prepared jutsu:** `CLEAR_PREPARED` and `CAST_PREPARED` (from `MOVE` when not attacking; beats starting a melee strike on the same frame).
4. **Weave state:** `WEAVE` and `TWIN_WEAVE` lock out melee strikes until released or dash-cancelled.
5. **Offense (melee):** `LIGHT` > `HEAVY` on a simultaneous same-frame press (at most one registers so a simultaneous press never both starts one strike and buffers the other). Starts immediately from `IDLE` or once `phase_elapsed >= transition_time` in `RECOVERY`; otherwise overwrites the single-slot buffer (`input_buffer = 0.3 s`, consumed at most once). Heavy and light attacks keep their full authored startup, active, and recovery windows against attack mashing.
6. **Movement:** Left stick / WASD moves in `MOVE` / `WEAVE` and pivots chained strikes in `ATTACK`; never interrupts dashes or attacks.

## Done when

- [x] Attacks start on their anticipation pose with no crossfade (`blend_time` 0 by default,
      still overridable per move). The authored anticipation frames still play, and contact
      frames don't move.
- [x] An explicit input priority, written down here and tested. Dash beats everything except
      death and the hit-stun lock. It cancels startup, active frames and recovery, and a dash
      out of startup deals no damage. Light attacks chain through their windows. Heavy attacks
      keep their startup and recovery.
- [x] The buffer consumes each press once. Mashing never queues more than one follow-up (there
      is already a test; extend it to dash-out-of-startup).
- [ ] Movement acceleration is reviewed against the talk's "almost none" advice and tuned with
      the human. Attack momentum stays separate from locomotion. *(Updated default from `35.0` → `150.0` (~2.4 frames to full speed at 6 m/s) with a live `Move Accel` slider in the lab for human tuning.)*
- [x] A lab slider for global game speed (for example 1.0 to 1.3). It's a cheap way to test
      whether faster combat is more fun before retuning individual timings, which the talk
      recommends (their +25 % experiment).
- [ ] Headless import and the full GUT suite pass. The human accepts it with a controller. *(Headless `--import` and 197/197 GUT tests pass; awaiting human controller playtest.)*

## Notes

- Instant startup means instant anticipation, not instant damage.
- No block or parry exists yet. If the human wants one, it gets its own ticket and the same top
  priority as dash.
- 2026-11-29 (gemini):
  - Set `TaijutsuMove.blend_time` default to `0.0` (and updated `wind_step.tres` and `gentle_palm.tres` moves to `0.0`); `PlayerAnimator.play_move()` skips pose snapshotting and crossfade when `blend_time == 0.0` while preserving per-move positive overrides capped at 75% of startup. Added non-negative validation in `TaijutsuStyle.validation_errors()`.
  - Opened defensive dash cancel across all `TaijutsuRouter` phases (`IDLE`, `STARTUP`, `ACTIVE`, `RECOVERY`), added `TaijutsuRouter.has_buffered_input()`, and updated `PlayerController.start_dash()` + `_tick_hit_stop()` to clear hit-stop, hit targets, slash/trail VFX, and buffered inputs cleanly on dash cancel.
  - Made input priority explicit in `PlayerController._poll_combat_inputs()` and `_tick_hit_stop()` (`DEAD`/`HIT_STUN` > `DASH` > `CAST_PREPARED` > `WEAVE` > `LIGHT` > `HEAVY`) so simultaneous presses never double-register or sneak a second move into the buffer.
  - Raised `PlayerController.acceleration` from `35.0` (~10 frames) to `150.0` (~2.4 frames to full speed) with isotropic 2D `move_toward` while keeping attack lunge momentum strictly driven by `TaijutsuMove.travel_at()`.
  - Added a `Game Speed` slider (`1.00x`–`1.35x`, step `0.05`) and a live `Move Accel` tuning slider (`35`–`300`) to `ShaderLabController`, backed by collision-safe substepping in `ShaderLabCombatPreview` (`steps = ceili(clock_scale)`, polling button actions only on substep 0 so `>1.0x` never tunnels through walls or double-buffers presses, and leaving host `Engine.time_scale` untouched).
  - Ran Godot `--headless --import` (clean) and full GUT suite (**197/197 passed**, 7734 asserts). Ready for review and controller feel-test.
- 2026-11-29: Human approved closeout. Controller playtest and final movement-acceleration acceptance were not separately recorded.
