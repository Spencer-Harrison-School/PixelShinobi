# T-016: Chakra bar + chakra flow

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-016-chakra-bar`
- **Depends on:** T-001

## Goal

Build `ChakraBar` from `docs/design/01-combat-and-magic.md` §3:
- a slow passive recharge;
- `flow(amount, target_id)` from taijutsu hits, with diminishing returns on the same target;
- `spend(cost) -> bool`;
- a fizzle cost;
- no recharge while weaving (`set_weaving(bool)`).

## May touch

- `game/core/combat/chakra_bar.gd`
- `game/tests/core/`

## Done when

- [ ] Pure logic (a RefCounted, or a Node with no scene dependencies) with GUT tests:
  - recharge over time;
  - the cap;
  - flow;
  - diminishing returns per target (and the reset);
  - spend succeeds or fails;
  - the weaving pause.
- [ ] Signals: `changed(current, max)`, `spent(amount)`, `insufficient(cost)`.
- [ ] Every tunable is exported: max, recharge rate, flow per hit, finisher bonus,
      diminishing factor and reset time, fizzle cost.

## Notes
