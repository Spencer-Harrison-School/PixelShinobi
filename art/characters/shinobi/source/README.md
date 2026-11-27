# Shinobi Mage source

Provenance for `game/actors/player/model/shinobi_mage.glb`.

- `build_models.py`: Codex's generator from T-014 (numpy + trimesh). Variant `k=0`, "Dusk
  Courier", produces `dusk_courier.glb`.
- `dusk_courier.glb`: the generated source mesh (about 70 parts, hex-named materials).
- `fighter_lineup.png`, `palette_lineup.png`: Codex's reference renders of the studies and the
  color variants.

Per-nature colors live in `../palettes.json`; the game recolors the material slots by nature.
Rebuild the rigged game model with `../rig_and_animate.py` (Blender). See
`../ANIMATIONS.md` for clips, preview commands and validation. `../clean_export.py`
remains the shared mesh preparation stage and can also export the static study.
