# T-016: Chakra bar + chakra flow

- **Owner:** codex
- **Status:** review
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

- [x] Pure logic (a RefCounted, or a Node with no scene dependencies) with GUT tests:
  - recharge over time;
  - the cap;
  - flow;
  - diminishing returns per target (and the reset);
  - spend succeeds or fails;
  - the weaving pause.
- [x] Signals: `changed(current, max)`, `spent(amount)`, `insufficient(cost)`.
- [x] Every tunable is exported: max, recharge rate, flow per hit, finisher bonus,
      diminishing factor and reset time, fizzle cost.

## Notes

- 2026-11-27: Started `codex/T-016-chakra-bar` from merged main `2d4655a` in its
  isolated worktree. `ChakraBar` is pure RefCounted logic. The owner calls `advance(delta)`;
  the bar starts full. `flow(amount, target_id)` returns actual gain, and `flow_hit()`
  applies exported hit and finisher amounts. Weaving pauses all gains but not per-target
  reset clocks. A zero reset time disables diminishing returns. `fizzle()` spends its
  exported cost through the same atomic spending path.
- Godot 4.7.2 import passed; all 14 GUT tests passed (12 chakra tests plus smoke and
  controller regression bridge, 46 assertions). Generated script UIDs are included.
  Awaiting independent review before any merge of this ticket.
