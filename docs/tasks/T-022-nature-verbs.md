# T-022: Nature verbs

- **Owner:** claude
- **Status:** review
- **Branch:** `claude/T-022-nature-verbs`
- **Depends on:** T-002

## Goal

Build `NatureVerbs`, the single place where a nature turns into behavior
(`docs/design/01-combat-and-magic.md` §4). Given a `Nature`, it provides:
- a damage profile (direct + burn over time);
- control (knockback, slow, stun);
- a ground effect to leave (fire patch, puddle, electrified);
- on-hit behavior (spread, soak, chain).

Shapes and taijutsu finishers both call it, at different scales.

## May touch

- `game/core/combat/nature_verbs.gd`
- `game/core/combat/` (ground-effect and status helpers)
- `game/data/natures/` (verb fields)
- `game/tests/core/`

## Done when

- [x] Ember and Tide verbs are implemented; Spark is stubbed with its data, ready for
      milestone 2.
- [x] Statuses (burning, soaked) apply and expire on enemies through `take_hit`.
- [x] Ground effects (fire patch, puddle) spawn and expire.
- [x] The pure parts (verb resolution, status stacking and expiry) are unit-tested.

## Notes

- 2026-11-27 (claude): Everything is in `game/core/combat/`:
  - `NatureVerbs` (static). `resolve(nature, jutsu, scale)` gives a `VerbProfile`, with the
    jutsu's `nature_overrides` applied. `for_cast(cast)` is for shapes, and `for_finisher(nature)`
    uses `Nature.finisher_scale`. `make_hit()` and `deliver()` send hits; `on_hit_targets()` is
    the pure spread and chain target picker.
  - `VerbProfile`: the resolved verbs. `statuses()` lists what a direct hit applies.
  - `Hit`: **the `take_hit(hit: Dictionary)` format** (keys `damage`, `knockback` as a Vector3
    impulse, `status`, `source`, `element`, `position`). Taijutsu, jutsu and ground patches all
    build hits through it.
  - `StatusSet`: pure statuses (burning, soaked, slowed, stunned). The same status never stacks
    in intensity; re-applying keeps the longer duration and the stronger dps or amount.
  - `GroundPatch` (Area3D): fire patch and puddle. Layer 6, mask 3, group `ground_effects`. It
    ticks hits on enemies inside it and frees itself when it expires. It's named `GroundPatch`
    because a class called `GroundEffect` shadows the `Nature.GroundEffect` enum.
- Spark: `data/natures/spark.tres` has stun, CHAIN on-hit and ELECTRIFY. Chain targeting works.
  ELECTRIFY spawns nothing yet (milestone 2: electrify puddles).
- Finisher scale shrinks the reach of the verbs (durations, radii, knockback, on-hit count). It
  doesn't change damage rates or slow strength, so finisher damage still comes from the move.
- SPREAD passes only the burn (no direct damage). CHAIN passes the full hit minus knockback.
  SOAK only affects the primary target.
- **For T-007 (codex):** an enemy should hold a `StatusSet`. In `take_hit(hit)`, apply
  `Hit.damage_of(hit)` and `Hit.knockback_of(hit)`, then call `statuses.apply_hit(hit)`. Each
  physics frame, take `statuses.tick(delta)` as damage, and multiply move speed by
  `statuses.move_speed_factor()` (0 while stunned). The enemy also needs to be in the
  `enemies` group, on collision layer 3. The tests use a fake enemy built this way.
- Not done here: reactions (Steam, Conduct, Burst) and soak-vs-burn interplay. Neither is in
  this ticket.
- Tests: `test_nature_verbs.gd`, `test_status_set.gd`, `test_ground_patch.gd`. All 34 tests
  pass headless. Branched from `claude/T-002-data-resources`, so merge T-002 first.
