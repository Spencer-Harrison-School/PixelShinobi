# T-127: Retire the Wind Step kicks from play

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-127-retire-wind-step`
- **Depends on:** T-126 (stacked on its branch so the board and decision log do not conflict)

## Goal

Drop the taekwondo-inspired Wind Step kicks from the game: they are too many animations to keep
up. Gentle Palm (Baguazhang) is the one playable style and the default everywhere.

Requested by the human in conversation, 2026-12-07.

## May touch

- This ticket, `docs/tasks/README.md`, `docs/decisions.md` (a PROPOSED row)
- `game/actors/player/player_controller.gd` (default style only)
- `game/render/run_picker.gd`, `game/core/data/animation_catalog.gd`
- `game/render/shader_lab_combat_preview.gd`, `game/render/shader_lab_controller.gd`
- `game/ui/combat_hud.gd`, `game/rooms/arena_main.gd` (default name and a comment)
- `game/tests/**` (expectations that assumed two styles)

## Done when

- [x] The run picker, the lab and the arena offer Gentle Palm only, and it is the default.
- [x] Wind Step clips are no longer listed in the lab's animation list.
- [x] Tests pass.
- [x] Human confirms (merge requested 2026-12-08). Removing the three kick clips from the GLB waits for the next rig export.

## Notes

### 2026-12-07, claude

- Followed the giant shuriken precedent (T-120): dropped from play, data kept dormant.
  `data/taijutsu/wind_step.tres` stays, and many tests still use it as a second-style fixture.
- `AnimationCatalog.STYLE_PATHS` lists Gentle Palm only. `AnimationCatalog.RETIRED_CLIPS`
  (`light_1`, `light_2`, `light_3`) names the kick clips that are still baked into
  `shinobi_mage.glb`; the GLB test allows them. The GLB is generated, so removing the clips is a
  rig re-export, not done here.
- Not removed: the kick-only lab shaders (`attack_sakuga_roundhouse`, `attack_sakuga_mae_geri`),
  the default `--capture-dir` kick capture in the lab, the `kick` contact family and its wind-arc
  hit shape, the `mocap_light_1` review clip and `art/animation_audition/` (T-125's roundhouse
  audition). They are dormant; say if they should go too.
- `docs/design/01-combat-and-magic.md` still lists Wind Step as "In game". It is locked, so the
  change is a PROPOSED row (61; renumbered from 57 at merge) in `docs/decisions.md`.
- GUT: 607 tests pass after updating 7 that assumed two selectable styles.
- Not checked in live play.
### 2026-12-08, claude

- Merged to `main` at the human's request. Conflicts: the decision row was renumbered 57 → 61
  (`main` had given 57 to T-126), the board kept `main`'s rows, and the Shader Lab keeps
  `SLIMES = 7`, `VFX_LIBRARY = 8`.
