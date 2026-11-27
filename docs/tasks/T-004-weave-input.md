# T-004: Controller support + weave input + Weave Lab

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-004-weave-input`
- **Depends on:** none (start first; this is the core input of the game)

## Goal

Get the human's **USB Xbox controller** working, and make sign weaving feel right on real
hardware before anything is built on top of it (`docs/design/01-combat-and-magic.md` §1 and
§5).

### 1. Controller support

- **Input map** for an Xbox controller (Godot joypad, XInput layout):
  - left stick (move) and right stick (aim and signs);
  - LT and RT as analog axes, with an exported press threshold;
  - A (dash), X (light), Y (heavy).
- Exported **deadzones** per stick.
- **Hot-plug:** handle `Input.joy_connection_changed`; use the first connected pad; keep
  working on keyboard and mouse when none is connected.
- **Keyboard and mouse fallback** as in the design doc (Shift + arrow keys to weave).

### 2. `WeaveInput` (owns the shared types)

- **Defines** the `Sign` enum (`UP`, `RIGHT`, `DOWN`, `LEFT`) and `WeaveResult` (mode, right
  signs, left signs). T-002 and T-003 use them; they don't redefine them.
- **Hold RT:** a weave with the right stick. Aim locks to its last direction.
- **Hold LT + RT:** a twin weave with both sticks. LT alone does nothing.
- **Flick:** deflection past the outer threshold (0.8), then a return below the inner
  threshold (0.3), snapped to the nearest cardinal. One flick gives one sign; no repeats
  while the stick is held out.
- **Release RT** emits the result. **Dash** cancels the weave.
- Signals: `sign_added(hand, sign)`, `weave_started(mode)`,
  `weave_released(result)`, `weave_cancelled`.
- Exported tunables: thresholds, the snap angle tolerance (for rejecting ambiguous
  diagonals), maximum signs per hand.

### 3. Weave Lab (debug scene)

`game/debug/weave_lab.tscn`, runnable on its own. It shows live:

- **Controller panel:** connected device name and index, connection events, and button states
  (A, X, Y, LT, RT).
- **Two stick visualizers** (left and right): a circle with the live stick dot, a fading
  motion trail, and rings for the deadzone, the inner threshold (0.3) and the outer threshold
  (0.8). The four cardinal snap sectors are drawn, and the sector lights up when a flick
  registers.
- **Trigger bars** for LT and RT, with the press-threshold line.
- **Weave state:** idle, weaving or twin; the active hand(s).
- **Sign trail:** big arrow glyphs for the current weave, per hand.
- **Flick log:** one row per flick, with time, hand, sign, peak deflection, angle and time to
  return. Rejected flicks (ambiguous diagonal, below the threshold) are shown in grey with the
  reason.
- **Result panel:** the last `WeaveResult`, matched against a test library (Bullet ↑ →,
  Wall ↓ ↓ ←, and one twin recipe), shown as CAST or FIZZLE.
  - Uses `JutsuMatcher` once T-003 lands; until then, a small local matcher.
- **Live tuning:** sliders for the deadzones, both thresholds and the snap tolerance.
  A "copy values" button prints them for pasting into the defaults.
- **Session recording:** a toggle writes a CSV of raw stick samples and flicks to `user://`,
  for tuning offline.

## May touch

- `game/core/weave/` (`weave_input.gd`, `sign.gd`, `weave_result.gd`)
- `game/debug/`
- `game/project.godot` (input map only)
- `game/tests/core/`

## Done when

- [x] Flick detection and snapping are unit-tested with simulated stick vectors: a clean
      flick, a held stick (no repeat), a slow drift (no flick), an ambiguous diagonal
      (rejected), and fast double flicks.
- [x] The Weave Lab runs with:
  `godot --path game res://debug/weave_lab.tscn`
- [x] **Human acceptance with the Xbox controller.** The human confirms:
  - [x] the controller is detected, and survives unplugging and plugging back in;
  - [x] both sticks and both triggers read correctly in the visualizers;
  - [x] quick flicks register every time, with no doubles or misses;
  - [x] diagonals behave as expected (snap or reject);
  - [x] Bullet (↑ →) and Wall (↓ ↓ ←) cast reliably while the left stick is moving;
  - [x] a twin weave works with both sticks;
  - [x] dash cancels a weave.
- [x] The tuned threshold values are recorded below and set as the defaults.

## Notes
- 2026-11-27 (claude): Implemented.
  - **Core:** `Sign`, `WeaveResult`, `FlickDetector` (pure), `WeaveInput` (node).
  - **Input map:** `GameInput.ensure_actions()` registers the button and key actions at
    runtime, in one reviewable place. This deviates from the "project.godot input map" note:
    T-005 should call it too. Analog sticks and triggers are read directly from the joypad, for
    raw values and custom deadzones.
  - **Tests:** 17 checks in `game/tests/core/flick_detector_test.gd`, all passing. It's a
    plain runner until GUT lands (T-001):
    `godot --headless --path game -s res://tests/core/flick_detector_test.gd`
  - **Weave Lab:** `game/debug/weave_lab.tscn`. Verified with a scripted keyboard run:
    UP RIGHT gave CAST Bullet; a diagonal was rejected as "ambiguous diagonal"; DOWN alone
    gave FIZZLE. The human's Xbox controller was detected as "XInput Controller (#0)".
  - **Waiting on:** the human's acceptance pass with the controller, then the tuned values as
    the defaults.
- 2026-11-27 (human): Acceptance passed on the USB Xbox controller ("feels good"). The shipped
  defaults stay as tuned: deadzones 0.15/0.15, inner 0.30, outer 0.80, snap tolerance 30°,
  trigger press 0.50.
