# T-006: Spell spawner + Bolt and Seal forms

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-006-spawner-forms`
- **Depends on:** T-003

## Goal

Build a `SpellSpawner` that turns a `SpellSpec` into nodes, plus a form base class with
`on_hit`, `on_end` and `on_tick` hooks. Implement the Bolt (↑) and Seal (↓, a ground zone)
forms, including grafts and amplify stats.

## May touch

- `game/spells/`
- `game/tests/spells/`

## Done when

- [ ] ↑, ↑↑, ↓, ↓↓, ↑↓ and ↓↑ all spawn correctly in the test room. Grey-box visuals are fine.
- [ ] Bolts fire along the player's `aim`, with an exported aim-assist cone.
- [ ] Grafts fire on the correct hook.

## Notes
