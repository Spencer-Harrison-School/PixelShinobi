# T-064: Layered impact feedback: flash, shake classes, rumble, per-style VFX, settings

- **Owner:** claude (reassigned from gemini by the human, 2026-11-29)
- **Status:** done
- **Branch:** `claude/T-064-layered-impact-feedback` (branched from the unmerged
  `codex/T-062-enemy-hit-reactions`, at the human's request; rebase onto `main` once T-062 lands)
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
- **Added with the human's approval:** `game/actors/player/player_controller.gd`, the contact
  call site and `take_hit` only. It is the one place that knows the move's reaction class, style
  family, infusion and damage on contact, and the one place that knows the player was hit.

## Done when

- [x] Hit flash: the struck enemy flashes for a frame or two, scaled by reaction class.
- [x] Shake and rumble strength come from the reaction class (stun < stagger < knockdown <
      flyback). Rumble plays whenever shake does and is on by default.
- [x] When the player gets hit, shake is much weaker than when the player hits.
- [x] Impact VFX match the style and nature: a compact chakra pulse for Gentle Palm, a
      directional wind arc for Wind Step, and nature layers for infused strikes (embers, a
      violet spark discharge, a splash). They support the pose and never hide it.
- [x] Damage numbers, small and pixel-snapped, behind a toggle. Whether to have them is the
      human's call. (Off by default.)
- [x] Player settings: sliders for shake, rumble, flash and hit stop strength, not just on/off.
- [x] Headless import and the full GUT suite pass. Reviewed at game zoom with the human.
      (The human accepted without a separate game-zoom session and asked for the merge.)

## Outcome

Everything is data in `CombatFeedbackProfile` (`render/default_combat_feedback_profile.tres`):

- **Reaction classes.** Per-class arrays in `Hit.Reaction` order (stun, stagger, flyback,
  pop-up, knockdown). Shake 1 / 2 / 4 / 2 / 3 px, rumble 0.14 / 0.24 / 0.55 / 0.32 / 0.42,
  flash 2-3 frames at 0.7-1.0 white. Weight order: stun < stagger <= pop-up < knockdown <
  flyback. Moves without an authored reaction (`reaction = -1`) keep the old 1 px / 2 px
  light/heavy behavior.
- **Rumble** is on by default and plays whenever shake does. The strong motor joins from
  stagger up. A shake setting of 0 also silences rumble.
- **Player hit:** `ImpactFeedback.received()` gives half a pixel at half duration (one 1 px
  jolt) and a weak-motor-only 0.1 rumble. That's well under the lightest hit the player lands.
- **Hit flash:** `Grunt.set_hit_flash(amount)` (and a `SparringPartner` override for the rig's
  slot materials) lerps toward white. The attacker's `ImpactFeedback` sets and clears it in
  real time, so the flash shows during hit stop.
- **Impact VFX:** new `render/impact_style.gdshader`. `family_vfx` maps contact families to
  shapes: `hand` gives a compact chakra pulse (Gentle Palm), `kick` gives a directional wind
  arc with trailing speed lines that sweeps along the strike (Wind Step). Infused strikes add
  a nature layer by `Element.Kind`: square embers, a flickering violet zigzag discharge, or a
  splash of droplets and a ring. The quads are smaller than the ink splat (0.42 / 0.55 m vs
  0.6 / 0.85 m) and stay open in the middle, so the pose shows through. Unmapped families,
  and the `Style & Nature Impact VFX` toggle when it is off, fall back to the T-042 ink
  splat for comparison.
- **Damage numbers:** `ui/damage_numbers.gd`: billboarded `Label3D`s inside the low-res
  world viewport, nearest-filtered and snapped to whole internal pixels along the camera
  axes. They rise 6 px, last 0.55 s, max 8. **Off by default**; human's call.
- **Settings:** a COMBAT FEEL section in the F2 drawer (`ui/visual_settings_panel.gd`) with
  0-200% sliders for screen shake, rumble, hit flash and hit stop, plus Rumble, Style VFX and
  Damage Numbers toggles. They write the shared default profile live. `hold_for()` applies the
  hit-stop slider to the player, the target and the sparring partner's contact hold.
- Tests: `tests/render/test_layered_impact_feedback.gd` (13 tests). Contact sheet of the
  shapes was rendered and checked in a real window (headless doesn't compile shaders).

### For the human at review

- Decide on damage numbers (toggle in F2).
- Compare the style VFX against the ink splat (toggle in F2) at game zoom.
- Rumble strengths are untested on a physical pad here.

## Notes

- Sound weight matters a lot: "tinny" sounds undercut good animation. Audit the T-042 hits for
  low end and body, and note any gaps here for an audio ticket.

### T-042 hit audio audit (2026-11-29)

Measured from the source WAVs with one-pole filters (approximate band shares of total energy):

| Move | File | RMS | < 150 Hz | 150-400 Hz |
|---|---|---|---|---|
| gp_opening_palm | hit_1.wav | -18.2 dBFS | 56% | 11% |
| gp_piercing_palm | hit_2.wav | **-26.0 dBFS** | **22%** | 12% |
| gp_double_palm | hit_3.wav | -20.1 dBFS | 59% | 11% |
| gp_double_palm_heavy | kick_2c.wav | -21.3 dBFS | 66% | 9% |
| light_1 | kick_1a.wav | -17.8 dBFS | 69% | 10% |
| light_2 | kick_1b.wav | -18.2 dBFS | 65% | 11% |
| light_3 | kick_2b.wav | -18.5 dBFS | 53% | 11% |
| charged_heavy | kick_2a.wav | -16.9 dBFS | 67% | 10% |

Gaps for an audio ticket:

1. **`gp_piercing_palm` (hit_2.wav) is the tinny one:** about 8 dB quieter than the rest and
   a third of their low end. Replace it or layer a body thump under it.
2. **Gentle Palm's heavy finisher is quieter than its lights** (kick_2c at -21 dBFS vs hit_1 at
   -18). Heavier reactions should sound heavier. Wind Step's charged heavy is correctly the
   loudest.
3. **Low-mid body (150-400 Hz) is thin everywhere** (~10%). The hits have sub thump and
   transient but little "meat" between. A short low-mid layer for stagger and up would help
   the heavier classes.
4. `sound_volume` is 0.2 (-14 dB) globally. Revisit once (1)-(3) are fixed and there's a mix.

### Audio pass (2026-11-29, at the human's request)

The human asked for louder hits with more body. Scope added: `art/audio/process_hits.py`,
`art/audio/README.md`, `art/audio/exports.json`, `game/audio/hits/*.wav`.

- `process_hits.py` gained a body-and-punch stage that works only on the recordings (no
  oscillator or layered sample, so T-042's rule holds): +5 dB bell at 220 Hz, a +7 dB low shelf
  at 110 Hz on `hit_2` only, then tanh saturation driven just far enough to reach a loudness
  target at a -1 dBFS peak. Lights land at -13.5 dBFS RMS and the charged heavies
  (`kick_2a`, `kick_2c`) at -11.5, so heavies now sound heavier than lights.
- Playback `sound_volume` 0.2 → 0.35 (+4.9 dB). The quietest hit (`hit_2`) is about 17 dB
  louder at playback than before, the loudest about 10 dB.
- After: every hit -13.5 / -11.5 dBFS RMS. `hit_2` low end went from 22% to 59% (now in line
  with the rest). The 150-400 Hz share stays at ~10-13%, but its absolute level rose with
  everything else.
- Re-export with `--sounds` pointing at the untracked originals (`sounds/` in the main checkout).
- Gaps 1-3 above are addressed; gap 4 (the full mix) remains. `hit_2` uses the heaviest drive
  (4.9) and may sound slightly crunchy; if so, lower `MAX_DRIVE` or re-record it.

### Merge (2026-11-29)

The human accepted the work ("I trust it") and asked for the merge to `main`, which also
landed T-062. Resolved against T-061: the hit-stop slider (`hit_stop_scale`) now scales every
`request_impact` hold on the `TimeScaleChannel`, replacing the earlier `hold_for()`.
`sound_volume` stays at `main`'s 0.4 over the louder exports. Style `.tres` files keep `main`'s
T-060 blend times and T-065 hitboxes. See the T-062 ticket for the enemy-side resolution.
