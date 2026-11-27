# T-019: Shinobi model in the render pipeline + palette swaps

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-019-shinobi-render`
- **Depends on:** T-009, T-015

## Goal

Show the Shinobi Mage through the pixel render pipeline:
- stylized materials per slot (Cloak, Trim, Scarf, ...);
- glowing Eyes;
- a `Palette` resource that recolors the slots at runtime from
  `art/characters/shinobi/palettes.json`;
- the trim lozenges able to light up as the chakra gauge (shader parameter: lit pip count).

## May touch

- `game/render/`
- `game/data/palettes/`
- `art/palettes/`

## Done when

- [ ] All 6 palettes from `palettes.json` exist as `.tres` and swap at runtime.
- [ ] The Trim material exposes `lit_pips` (0–N) for the chakra gauge display.
- [ ] Before/after screenshots at the 35° camera, at 320×180 and 640×360.

## Notes
