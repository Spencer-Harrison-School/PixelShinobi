# T-004: Weave input reader

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-004-weave-input`
- **Depends on:** T-002

## Goal

Build a `WeaveInput` node that turns trigger and stick input into rune flicks and a
`WeaveResult`:
- RT means a single weave with the right stick.
- LT + RT means a twin weave with both sticks.

Flick = deflection past 0.8, then a return below 0.3, snapped to the 4 cardinals.

## May touch

- `game/core/weave/weave_input.gd`
- `game/project.godot` (input map only)
- `game/tests/core/`

## Done when

- [ ] Input actions are defined in the input map for controller and for the provisional
      keyboard and mouse scheme.
- [ ] Signals: `rune_added(hand, rune)`, `weave_started(mode)`,
      `weave_released(result: WeaveResult)`, `weave_cancelled`.
- [ ] Thresholds are exported variables.
- [ ] Flick-detection logic is unit-tested with simulated vectors.
- [ ] The weave-length cap is respected; extra flicks are ignored.

## Notes
