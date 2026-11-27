# T-004: Weave input reader

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-004-weave-input`
- **Depends on:** T-002

## Goal

Build a `WeaveInput` node that turns trigger and stick input into sign flicks and a
`WeaveResult` (`docs/design/01-combat-and-magic.md` §1 and §5):
- **Hold RT:** a single weave with the right stick. While RT is held, the right stick reads
  signs instead of aiming, and the aim locks to its last direction.
- **Hold LT + RT:** a twin weave with both sticks. LT alone does nothing.
- **Flick:** deflection past 0.8, then a return below 0.3, snapped to the 4 cardinals.
- **Cost:** each sign spends 1 chakra pip from `ChakraGauge` (T-016). Refuse the sign when no
  chakra is left.

## May touch

- `game/core/weave/weave_input.gd`
- `game/project.godot` (input map only)
- `game/tests/core/`

## Done when

- [ ] Input actions exist for controller and keyboard/mouse (the provisional scheme in the
      design doc).
- [ ] Signals: `rune_added(hand, rune)`, `weave_started(mode)`,
      `weave_released(result: WeaveResult)`, `weave_cancelled`.
- [ ] Thresholds are exported variables.
- [ ] Flick detection is unit-tested with simulated vectors.
- [ ] The weave-length cap and the chakra cost are respected; extra flicks are ignored.

## Notes
