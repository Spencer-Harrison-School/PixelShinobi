# T-023: Combat HUD

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-023-combat-hud`
- **Depends on:** T-004, T-016

## Goal

The minimal HUD milestone 1 needs:
- a **chakra bar**: current/max; flashes on `insufficient`;
- a **known-jutsu scroll list**: up to 4 entries, each showing its name, sign arrows and cost;
  greyed out when unaffordable;
- a **sign trail**: the glyphs woven so far, shown near the player's hands as they're flicked
  (`WeaveInput.sign_added`); it clears on release or cancel, and shakes on a fizzle.

## May touch

- `game/ui/`

## Done when

- [ ] All three read clearly at 640×360 and 320×180. The UI is drawn at native resolution, per
      the render spec.
- [ ] They're driven only by signals (no polling of player internals).

## Notes
