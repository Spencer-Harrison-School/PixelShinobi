# T-006: Spell spawner + Bolt and Sigil forms

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-006-spawner-forms`
- **Depends on:** T-003

## Goal

Build a `SpellSpawner` that turns a `SpellSpec` into nodes, plus a form base class with
`on_hit`, `on_end` and `on_tick` hooks. Implement the Bolt and Sigil forms, including grafts
and amplify stats.

## May touch

- `game/spells/`
- `game/tests/spells/`

## Done when

- [ ] ↑, ↑↑, ↓, ↓↓, ↑↓ and ↓↑ all spawn correctly in the arena. Grey-box visuals are fine.
- [ ] Bolts aim along the player's heading, with an exported aim-assist cone.
- [ ] Grafts fire on the correct hook.

## Notes

- **Scope change (2026-11-27, design v0.2):** the forms are Bolt (↑) and **Seal** (↓, formerly Sigil). Bolts aim along the aim direction, not the movement heading.
