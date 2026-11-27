# T-019: Shinobi model in the render pipeline + nature colors

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-019-shinobi-render`
- **Depends on:** T-009, T-002

## Goal

Show the Shinobi Mage through the pixel render pipeline, colored by chakra nature:
- stylized materials per slot (Cloak, Trim, Scarf, ...);
- glowing Eyes;
- `Nature` resources recolor **every** slot at runtime (starting values are in
  `art/characters/shinobi/palettes.json`);
- the nature's effect color is available for jutsu effects.

## May touch

- `game/render/`
- `game/data/natures/` (color fields only)

## Done when

- [ ] Tide, Ember and Spark swap at runtime on the same model.
- [ ] The eyes and the trim glow subtly in the nature's color.
- [ ] Before/after screenshots at the 35° camera, at 320×180 and 640×360.

## Notes
