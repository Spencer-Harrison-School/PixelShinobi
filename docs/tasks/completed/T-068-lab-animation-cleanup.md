# T-068: Lab and animation list cleanup: base clips and the two styles only

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-059-ninja-run-locomotion` (done alongside T-059 at the human's request)
- **Depends on:** none

## Goal

The human, 2026-11-29: "drop all the WC and WS animations we generated, they aren't needed …
We only care about our base animations and the 2 combat style animations for now … we don't
need the legacy presets … we want that list of animations to be up to date in our dev process."

So the generated martial library (the 12 `wc_*` clips, the 12 `ws_*` clips and the Wing Chun
style) and the old placeholder strikes (`launcher`, `guard_break`, `dash_strike`) leave the
game. One catalog lists the clips we work on, and the lab and tests read it, so the list can't
drift from the GLB again.

## May touch

- `game/core/data/animation_catalog.gd` (new)
- `game/render/shader_lab_controller.gd`, `shader_lab_review.gd`
- `game/data/taijutsu/wing_chun.tres` (delete)
- `game/actors/enemies/sparring_partner.gd`, `game/debug/combat_animation_lab.gd` (style swap only)
- `art/characters/ronin_shinobi/export_game_glb.py`, `game/actors/player/model/shinobi_mage.glb`
- `game/tests/`
- `docs/tasks/todo/T-068-lab-animation-cleanup.md`, `docs/tasks/README.md`

## Done when

- [x] `AnimationCatalog` lists the base clips (idle, run, dash, weave, twin_weave,
      cast_release, hit, death) and the moves of the styles in use (Wind Step, Gentle Palm,
      read from their `.tres`).
- [x] The GLB holds exactly those clips plus the review-only mocap clips. A test fails if
      the catalog and the GLB disagree.
- [x] The lab shows one always-visible ANIMATIONS list grouped by catalog section, with `run`
      in it. No legacy presets, no auto-cycle combo, no Wing Chun or generated clips.
      Review mode's clip picker uses the catalog, with the mocap review clips at the end.
- [x] Wing Chun is gone. The sparring dummy and the debug combat lab use the remaining styles.
- [x] Headless import and the full GUT suite pass.

## Notes

- The old Shinobi source (`art/characters/shinobi/rig_and_animate.py`, `martial_moves.json`)
  is untouched; it's retired in T-054. Only the Ronin export and the game stop using it.
- 2026-11-29 (claude): Done.
  - `AnimationCatalog` (`game/core/data/animation_catalog.gd`) lists the 8 base clips plus the
    moves of Wind Step and Gentle Palm. The lab's `STYLE_PATHS` now points at it.
  - The Ronin export bakes 17 clips: those 15 plus the 2 mocap review clips. It used to bake
    44 (the 24 generated `ws_*`/`wc_*` clips and `launcher`, `guard_break` and `dash_strike`
    are gone).
  - The lab has one always-visible ANIMATIONS list, grouped Base / Wind Step / Gentle Palm,
    with GLB reload beside it. A clip that's missing from the GLB shows as a disabled button.
    The legacy preset buttons, the auto-cycle combo loop and the hard-coded clip lists are
    removed; a picked clip simply repeats. The `--capture-dir` kick stills keep a private
    set-up helper.
  - Review mode's picker uses the catalog order, with the `mocap_*` review clips last.
  - `wing_chun.tres` is deleted. The sparring dummy strikes with Gentle Palm's opening palm,
    and the debug combat lab offers Wind Step and Gentle Palm.
  - Tests: `test_glb_holds_exactly_the_catalog_clips_plus_review_mocap` fails if the GLB and
    the catalog disagree. The lab test checks that the ANIMATIONS list is exactly the catalog,
    with `run` included. GUT 188/188.
- 2026-11-29: Human approved closeout. The catalog and lab cleanup are in main.
