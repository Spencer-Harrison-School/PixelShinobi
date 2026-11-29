# T-053: Ronin Shinobi phase 5: surface, patterns and chakra natures

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-053-ronin-surface-natures`
- **Depends on:** T-052

## Goal

Do D4 for every part: material slots made for recolouring by nature, scripted textures, and the pattern motif per nature (Ember, Tide and Spark for v1; Gale and Stone later). Then the pixel readability pass at gameplay zoom.

The plan is in `docs/tech/ronin-shinobi-build-plan.md`, Phase 5. Every part goes through the
detail passes in section 1 and must pass the checks in section 2.

## May touch

- `art/characters/ronin_shinobi/`
- `docs/tasks/todo/T-053-ronin-surface-natures.md`, `docs/tasks/README.md`

## Done when

- [ ] Every part in this phase has reached the passes the plan gives it, with comparison images
      in `art/characters/ronin_shinobi/review/` and the human's sign-off.

## Notes
- 2026-11-28 (claude), first pass. The human signed off Phase 2 and asked for four things: the
  nature colour schemes (with today's model as the baseline), more dangling ragged bits, a more
  prominent coat (reference/coat_layer.png), and a shared markings material that glows with
  the chakra nature. New references are in `reference/sheet_natures_closeup.webp` and
  `reference/coat_layer.png`.
  - **Coat (T-049 territory, done here at the human's request):**
    - The over-robe panels are one cloth (only the two front flaps are patterned).
    - They are longer and wider, so they overlap into one flared skirt.
    - The outer sleeves now reach past the elbow, wider at the open end.
  - **Rags (T-052 territory):**
    - `fabric.strip_geometry` and `fabric.rags` hang 2-3 long torn strips (6-17 cm) from every
      panel's torn end. They follow gravity, sway, twist and taper, and are weighted to the
      panel's last bone.
    - Five more strips hang from each outer sleeve's open end.
  - **Markings** (`markings.py`, slot `markings`):
    - Thin raised strips are laid on each host's final surface after the fit pass, and copy
      their weights from it. They are hem scrollwork on the 8 coat panels (a border-framed
      wave with curls) and an engraved scroll on all 8 shoulder lames.
    - The hood's five stitch marks also use the slot.
    - In Blender they glow at `markings_glow` per nature.
  - **Natures** (`natures.json`):
    - Baseline (today's model), Fire, Wind, Earth, Lightning and Water, all 13 Ronin slots
      each, plus the markings colour and glow, eyes and effect.
    - Built from the sheet's palettes and variants, then iterated against them in
      `review/natures_lineup.png` (built by `lineup.py`). In the first iteration the inner
      layers were too saturated; Wind and Water flaps now use the sheet's pale brocade.
  - **Game:**
    - `natures_to_game.py` copies the palettes into `game/data/natures/{ember,tide,spark}.tres`
      (Ronin slot keys added; old keys kept).
    - `ShinobiNatureRenderer` handles the `markings` slot: the nature's markings colour, or its
      effect colour as a fallback, at `markings_glow_intensity` (default 1.4; 2.2 blew out to
      white in-engine). The material is flat and edge-free so the lines stay sharp, like the
      eyes.
    - GLB re-exported: 16 slots including `markings`, 177k triangles.
    - New `tests/render/test_ronin_natures.gd`; suite 185/185.
    - In-game capture: `review/natures_ingame.png`.
  - **Open:**
    - The sheet's Lightning is violet, but the game's Spark jutsu effect colour is yellow
      (ffe066). The palette follows the sheet, and the effect colour is untouched: needs the
      human's call.
    - Wind and Earth have no game nature yet (post-v1).
    - The markings motif is the same for every nature; the sheet uses per-nature motifs.
- 2026-11-29 (claude): the Spark question is settled. The human chose violet everywhere, which
  T-058 did (`effect_color` b58cff, now written from `natures.json`).
- 2026-11-29: The human closed the remaining Ronin phases. Palette and markings work landed, and T-058 settled the Spark color.
