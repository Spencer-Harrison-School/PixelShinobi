# T-004: Weave input reader

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-004-weave-input`
- **Depends on:** T-002

## Goal

Build a `WeaveInput` node that turns trigger and stick input into signs and a `WeaveResult`
(`docs/design/01-combat-and-magic.md` §1 and §5):
- **Hold RT:** a weave with the right stick. While it's held, the right stick reads signs
  instead of aiming, and the aim locks to its last direction.
- **Hold LT + RT:** a twin weave with both sticks. LT alone does nothing.
- **Flick:** deflection past 0.8, then a return below 0.3, snapped to the 4 cardinals.
- **Release RT** emits the result.
- **Dash** while weaving cancels it (no cost).
- Signs are free; the chakra cost is charged at cast time (T-016 and the player, not here).

## May touch

- `game/core/weave/weave_input.gd`
- `game/project.godot` (input map: weave, twin weave, light, heavy)
- `game/tests/core/`

## Done when

- [ ] Input actions exist for controller and keyboard/mouse (the provisional scheme in the
      design doc).
- [ ] Signals: `sign_added(hand, sign)`, `weave_started(mode)`,
      `weave_released(result: WeaveResult)`, `weave_cancelled`.
- [ ] Thresholds and the maximum signs per hand (default 6) are exported.
- [ ] Flick detection is unit-tested with simulated stick vectors.

## Notes
