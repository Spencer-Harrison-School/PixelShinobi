# T-016: Chakra gauge + wisps from fallen enemies

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-016-chakra`
- **Depends on:** T-002, T-007

## Goal

Build the chakra economy from `docs/design/01-combat-and-magic.md` §3:
- enemies release chakra wisps on death (count from `EnemyDef`, +1 for taijutsu kills);
- the wisps are pulled toward the player within a radius;
- picking them up fills a `ChakraGauge` (pips, cap 6);
- each sign spends 1 pip; a twin weave needs a full gauge;
- there is no passive regen.

## May touch

- `game/core/combat/chakra_gauge.gd`, `game/core/combat/chakra_wisp.gd` (+ scene)
- `game/ui/` (fallback ring at the feet)
- `game/tests/core/`

## Done when

- [ ] `ChakraGauge` is pure logic with GUT tests: gain, spend, cap, full check, signals.
- [ ] Wisps spawn from an enemy's `died(position, killed_by_taijutsu)` signal and home in on
      the player within an exported radius.
- [ ] A placeholder pip display shows (a ring at the feet). The poncho-trim display comes later
      (T-019).
- [ ] Every tunable is exported or comes from data.

## Notes
