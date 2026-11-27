# T-022: Nature verbs

- **Owner:** claude
- **Status:** todo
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

- [ ] Ember and Tide verbs are implemented; Spark is stubbed with its data, ready for
      milestone 2.
- [ ] Statuses (burning, soaked) apply and expire on enemies through `take_hit`.
- [ ] Ground effects (fire patch, puddle) spawn and expire.
- [ ] The pure parts (verb resolution, status stacking and expiry) are unit-tested.

## Notes
