# T-015: Shinobi model cleanup + design refocus

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-015-shinobi-refocus`
- **Depends on:** T-014

## Goal

Turn the chosen Dusk Courier study (from T-014) into the game's player model, and rewrite the
design for the shinobi-brawler direction.

## May touch

- `art/characters/shinobi/`
- `game/actors/player/model/`
- `docs/design/`, `docs/tech/architecture.md`, `docs/decisions.md`, `docs/tasks/`
- `AGENTS.md`

## Done when

- [x] `art/characters/shinobi/clean_export.py` (Blender) turns the source GLB into
      `game/actors/player/model/shinobi_mage.glb`:
  - 1 mesh instead of 70 objects;
  - 12 named material slots;
  - 1.8 m tall, origin at the feet, front facing +Z;
  - colors corrected from sRGB to linear.
- [x] The palettes are recorded as data (`palettes.json`), not as 5 duplicate GLBs.
- [x] The model imports in Godot 4.7 cleanly; `shinobi_preview.tscn` renders it.
- [x] Design v0.2 is written, with decisions #15–22, the re-scoped board and new tasks.

## Notes

- 2026-11-27 (claude): Source copied from Codex's T-014 work (`source/`: build scripts plus
  `dusk_courier.glb`).
  - Rebuild: `blender --background --factory-startup --python art/characters/shinobi/clean_export.py`.
  - The model is **static** (no rig); T-018 covers rigging.
  - Codex's other two studies (Cinder Kite, Reed Oracle) stay on its branch, unused.
  - Claude's earlier T-013 prototypes were scrapped at the human's request.

- Codex review after the human merged e798cb8: inspected the refocus and cleanup script, and verified the exported GLB in Blender as one mesh with 12 material slots and 1.8 m height. Godot import/render verification remains as recorded by Claude. Marked done following the human handoff.
