# T-060: Snappy attack startup, defensive cancels and input priority

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-060-snappy-startup-and-cancels`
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

## Done when

- [ ] Attacks start on their anticipation pose with no crossfade (`blend_time` 0 by default,
      still overridable per move). The authored anticipation frames still play, and contact
      frames don't move.
- [ ] An explicit input priority, written down here and tested. Dash beats everything except
      death and the hit-stun lock. It cancels startup, active frames and recovery, and a dash
      out of startup deals no damage. Light attacks chain through their windows. Heavy attacks
      keep their startup and recovery.
- [ ] The buffer consumes each press once. Mashing never queues more than one follow-up (there
      is already a test; extend it to dash-out-of-startup).
- [ ] Movement acceleration is reviewed against the talk's "almost none" advice and tuned with
      the human. Attack momentum stays separate from locomotion.
- [ ] A lab slider for global game speed (for example 1.0 to 1.3). It's a cheap way to test
      whether faster combat is more fun before retuning individual timings, which the talk
      recommends (their +25 % experiment).
- [ ] Headless import and the full GUT suite pass. The human accepts it with a controller.

## Notes

- Instant startup means instant anticipation, not instant damage.
- No block or parry exists yet. If the human wants one, it gets its own ticket and the same top
  priority as dash.
