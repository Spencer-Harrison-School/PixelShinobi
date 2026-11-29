# T-064: Layered impact feedback: flash, shake classes, rumble, per-style VFX, settings

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-064-layered-impact-feedback`
- **Depends on:** T-062 (reaction classes)

## Goal

The Dreamscaper talk treats game feel as many small layers that add up. In order: attack
animation, hit flash, damage numbers, hit reaction, hit translation, hit stop, impact VFX,
camera shake, controller rumble, impact sound. We have some of these. This ticket fills in the
rest and ties each layer's strength to the hit's reaction class, so it's driven by data rather
than tuned per move.

## What we have now

- Ink impact burst, shake only on confirmed contact (1 px light, 2 px heavy), recorded hit
  sounds (T-042), and on/off toggles in `CombatFeedbackProfile`.
- Rumble exists but is off by default. There's no hit flash and no damage numbers. Every style
  and nature uses the same burst shape (tinted by nature).

## May touch

- `game/render/` (feedback, shaders, profile)
- `game/actors/enemies/` (flash material hook only)
- `game/ui/` (damage numbers, settings sliders)
- `game/tests/render/`
- `docs/tasks/todo/T-064-layered-impact-feedback.md`, `docs/tasks/README.md`

## Done when

- [ ] Hit flash: the struck enemy flashes for a frame or two, scaled by reaction class.
- [ ] Shake and rumble strength come from the reaction class (stun < stagger < knockdown <
      flyback). Rumble plays whenever shake does and is on by default.
- [ ] When the player gets hit, shake is much weaker than when the player hits.
- [ ] Impact VFX match the style and nature: a compact chakra pulse for Gentle Palm, a
      directional wind arc for Wind Step, and nature layers for infused strikes (embers, a
      violet spark discharge, a splash). They support the pose and never hide it.
- [ ] Damage numbers, small and pixel-snapped, behind a toggle. Whether to have them is the
      human's call.
- [ ] Player settings: sliders for shake, rumble, flash and hit stop strength, not just on/off.
- [ ] Headless import and the full GUT suite pass. Reviewed at game zoom with the human.

## Notes

- Sound weight matters a lot: "tinny" sounds undercut good animation. Audit the T-042 hits for
  low end and body, and note any gaps here for an audio ticket.
