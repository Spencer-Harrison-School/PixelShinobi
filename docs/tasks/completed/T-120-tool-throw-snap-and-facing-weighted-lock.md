# T-120: Ninja tool throw target snap and facing-weighted taijutsu lock

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-120-tool-throw-snap-and-facing-weighted-lock`
- **Depends on:** none

## Goal

Two targeting fixes. B (ranged) ninja tool throws snap fully onto an enemy inside a narrow
(about 60 degree) forward cone out to the throw's real range, so the player still has to aim
roughly at the enemy. Taijutsu lock (T-110) stops turning the player 180 or 360 degrees onto an
enemy they did not mean to hit by preferring enemies near the requested facing.

## Current behavior (measured at ticket creation)

- **B throws** go through the T-065 limb assist path in `PlayerController` (the
  non-pressure branch near `player_controller.gd:1232`). They search the style's
  `assist_cone_degrees = 35` (half-angle, so 70 degrees total) out to `assist_range = 3 m`, then
  turn only partway (`aim_assist_strength = 0.75`). A shuriken flies about
  `projectile_speed 15 * projectile_lifetime 0.65 ≈ 9.75 m`, so anything beyond 3 m gets no help
  at all, and a near target gets a partial turn that can still miss.
- **Taijutsu lock** (`TaijutsuSelector.lock_target`) picks the **nearest** enemy in the union of
  the 225-degree front cone (to R) and the 360-degree inner circle (to R/2). Angle never outranks
  distance (decision 48). So an enemy slightly closer behind the player wins over one in front,
  and the player spins round to hit it.

## Throw snap contract

- Applies to every B action of type `THROW` (shuriken, kunai, giant shuriken) and to the
  shuriken Y fan's centre line. Twin spin and melee links keep their current behavior.
- Eligible: enemies inside a **60-degree total cone** (30 either side) centered on the requested
  throw direction, out to the tool's **effective throw range** (derived from its own flight data,
  `projectile_speed * projectile_lifetime`, or an explicit override on `NinjaToolDef`). Use the
  same eligibility as T-110 (`is_lockable`: alive, targetable, clear sight line).
- Pick the enemy with the **smallest angle** from the requested direction, distance as a small
  secondary weight (like `assist_target`'s score). Throwing is about aim, so angle leads here.
- **Full snap:** the committed throw direction points straight at the chosen enemy (horizontal),
  and the character faces it. With no eligible enemy, throw in the requested direction as now.
- The aim-assist off setting disables the snap; document how `aim_assist_strength` applies (full
  snap when on is fine if stated).
- Tunables on `NinjaToolDef` (e.g. `throw_snap_cone_degrees = 60`, `throw_snap_range = 0` meaning
  "derive from flight"), not constants.

## Taijutsu facing weighting contract

- Keep T-110's zones (225-degree cone to R, 360-degree circle to R/2) and everything else
  (wall checks, facing turn at move start, per-chain-move reselection).
- Change only the ranking: prefer enemies near the requested facing. Recommended shape:
  - A **front priority cone** (tunable on `TaijutsuStyle`, start at about 90 degrees total). If
    any eligible enemy is inside it, choose the nearest of those.
  - Only when nobody is in the front cone, fall back to the rest of the eligible set (sides,
    then behind within R/2), ranked by a weighted score such as
    `distance * (1 + facing_weight * angle / PI)`, so a rear enemy is chosen only when it is
    clearly the only sensible target.
- Deterministic tie-breaking as in T-110. The weights are exported resource fields.
- Record the change against decision 48 ("angle never outranks distance") as a new `PROPOSED`
  row in `docs/decisions.md`.

## May touch

- `game/core/combat/taijutsu_selector.gd` (pure throw-snap and weighted lock selection)
- `game/core/data/ninja_tool_def.gd`, `game/core/data/taijutsu_style.gd` (exported tunables)
- `game/data/tools/*.tres`, `game/data/taijutsu/*.tres` (tuning values)
- `game/actors/player/player_controller.gd` (throw-path target acquisition and facing)
- `game/render/shader_lab_controller.gd`, `shader_lab_combat_preview.gd` (cone/target overlay)
- `game/render/vfx/taijutsu_reach_overlay.gd` (the existing T-110 overlay the cones are drawn in)
- `game/render/run_picker.gd` (giant shuriken removal, added at the human's request)
- `game/tests/` and generated `.uid` files
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`

## Done when

- [x] B throws snap fully onto the best enemy inside a 60-degree total cone out to the tool's
      effective throw range; an enemy just outside the cone is not snapped to; no target means
      a straight throw in the requested direction.
- [x] Shuriken and kunai (it still sticks in, and wires to, the snapped target) use the snap,
      and so does the shuriken Y fan's centre line; twin spin and melee link moves are
      unchanged. ~~Giant shuriken~~: dropped from play instead (see Notes).
- [x] Taijutsu lock picks an enemy in the front priority cone over a nearer one to the side or
      behind; a rear/side enemy is still chosen when nobody is in front. Both styles, every chain
      move.
- [x] Pure tests: throw cone edges, range edge, angle-beats-distance choice, blocked and dead
      targets, no-target; lock front-priority over nearer rear enemy, fallback to rear when front
      is empty, tie-breaking. Existing T-110 lock tests updated where their expectation changes.
- [ ] Shader Lab shows the throw snap cone and the taijutsu front priority cone; verified in the
      arena with a crowd around the player. (Overlay implemented; not yet checked by eye.)
- [x] Full GUT and import pass (580/580). The human merged to main on 2026-12-03 without an independent agent review.

## Notes

- Requested by the human on 2026-12-03.
- The 60-degree throw cone is deliberately narrow: the player must aim near the enemy, the game
  only finishes the aim.

## Outcome (claude, 2026-12-03)

Full GUT and import pass: 580 tests, 10299 asserts.

### Throw snap

- `TaijutsuSelector.throw_snap_target` (pure): eligible inside `cone_degrees` total (edge
  inclusive) and within range; score `angle / half_cone + 0.25 * distance / range` (the T-065
  score), so aim leads and distance only breaks near-ties. Optional `is_clear` callback.
- `NinjaToolDef.throw_snap_cone_degrees` (60 on kunai and shuriken; 0 = off) and
  `throw_snap_range` (0 = `projectile_speed * projectile_lifetime`: kunai 10.8 m, shuriken
  10.5 m). `is_throw_move()` covers a THROW B move and the shuriken fan link.
- `PlayerController`: throw moves acquire `_throw_target` at move start (same `is_lockable` and
  wall line check as T-110), face it fully, and add no step pull. At release
  (`_refresh_throw_aim`) the throw re-points at the target's current position, so an enemy that
  moved during startup is still hit; a target that died meanwhile drops the snap.
- Aim assist off disables the snap. When it is on the snap is always full; `aim_assist_strength`
  does not scale it.

### Facing-weighted taijutsu lock

- `TaijutsuSelector.lock_target` gains `front_degrees` and `facing_weight` (defaults 0 keep
  T-110 behavior for other callers). Enemies inside the front priority cone always beat enemies
  outside it; within each group the lowest `distance * (1 + weight * angle / PI)` wins.
- `TaijutsuStyle.lock_front_degrees = 90`, `lock_facing_weight = 1.0` (both styles).
- Decision 51 (PROPOSED) records the change against decision 48.

### Shader Lab

The "Show taijutsu reach" overlay now also draws the green 90-degree front priority lines and
the equipped tool's magenta throw snap cone, with a red ring on the snapped enemy during a throw.

### Giant shuriken dropped from play

At the human's request mid-ticket ("drop it from the game"), the giant shuriken is no longer
selectable: removed from `RunPicker.TOOL_IDS` (arena F2 and Shader Lab), the lab's tool rig
picker, the player's `ninja_tool` export enum and the lab's control hint. Its code, data,
models, clips and tests stay in place and still pass (`set_ninja_tool` still accepts it), so it
can come back by restoring those lists. The Shader Lab "Ninja Tools" model turntable still shows
its model. Tests that walked the picker list were updated (12 moves, picker index 2 = sword,
lab pause check pinned to the kunai).

Merged to `main` on 2026-12-03 at the human's request. Still open: an eye check of the overlay
in the Shader Lab and of the snap/lock feel in the arena with a crowd.
