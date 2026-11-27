# T-008: Auto-cast + mana on the hat

- **Owner:** codex
- **Status:** dropped (superseded by T-016 and T-017, design v0.2)
- **Branch:** `codex/T-008-autocast-mana`
- **Depends on:** T-005, T-007

## Goal

Make the player auto-cast at the nearest enemy, with behavior from the `Nature`. Hits generate
mana. The hat displays mana pips (grey-box pips are fine). Each rune costs 1 pip, and a twin
weave needs a full hat.

## May touch

- `game/actors/player/`
- `game/core/combat/mana.gd`
- `game/tests/core/`

## Done when

- [ ] Auto-cast fire rate, damage and mana-per-hit are exported or data-driven.
- [ ] The mana component is unit-tested: gain, spend, cap, and the full-hat check.
- [ ] Pips are visible on or around the hat.

## Notes
