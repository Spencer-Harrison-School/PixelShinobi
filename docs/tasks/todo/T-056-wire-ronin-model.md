# T-056: Wire Ronin Shinobi model into shader lab and main game

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-056-wire-ronin-model`
- **Depends on:** T-049

## Goal

Replace `game/actors/player/model/shinobi_mage.glb` with the working T-049 Ronin Shinobi 3D model, adapting all current animations to the Ronin's A-pose / stretched-leg skeleton and wiring its materials, nature recoloring, cloth springs, and mocap review references into both the Shader Lab and the main game.

## May touch

- `art/characters/ronin_shinobi/export_game_glb.py`
- `game/actors/player/model/`
- `game/render/shinobi_nature_renderer.gd`
- `game/render/mocap_reference/`
- `game/data/cloth/shinobi_cloth_springs.tres`
- `game/tests/actors/test_cloth_springs.gd`
- `game/tests/actors/test_melee_exchanges.gd`
- `docs/tasks/todo/T-056-wire-ronin-model.md`
- `docs/tasks/README.md`

## Done when

- [x] `art/characters/ronin_shinobi/export_game_glb.py` builds the T-049 Ronin, adapts and bakes all 44 game animation clips onto the Ronin rig (including A-pose arm retargeting, symmetric legs, natural finger poses, secondary cloth motion, and mocap clips), exports `game/actors/player/model/shinobi_mage.glb`, and refreshes `game/render/mocap_reference/*.json`.
- [x] `ShinobiNatureRenderer` supports Ronin's material slots (including embedded brocade textures and glowing chakra-colored eyes) across Ember, Tide, and Spark natures while keeping skin and hair natural.
- [x] `shinobi_cloth_springs.tres` and `test_cloth_springs.gd` drive Ronin's 4 scarf pennons and skirt panels cleanly.
- [x] Godot headless import succeeds and all GUT tests pass (183/183).
- [x] Visual renders from Shader Lab, Shinobi Render Test, and `arena_main.tscn` verify clean silhouette, poses, animations, and nature recoloring.

## Notes

- 2026-11-28 (gemini):
  - **Exporter (`art/characters/ronin_shinobi/export_game_glb.py`)**:
    - Re-runnable command whenever the Ronin model advances in T-050–T-054:
      `blender --background --factory-startup --python art/characters/ronin_shinobi/export_game_glb.py`
    - Builds T-049 Ronin (`build.build()`), applies `studio.surface()` wave-brocade textures (`pattern`, `armour`), assigns a dedicated `Eyes` material to `Iris -1`/`Iris 1` so irises glow independently from metallic `gold` trim, aligns skirt `.01` bone rolls radially outward for clean `ClothPanelModifier` hinging, applies non-Armature modifiers (`SOLIDIFY`), and joins visible garments + exposed hands into one 15-surface skinned mesh (`RoninShinobi`, 111 bones).
    - **Animation adaptations for the new body**:
      - Exact per-bone rest-pose retargeting from the old downward arm rest pose onto Ronin's 45° A-pose arms (`UpperArm`, `Forearm`, `ForearmTwist`, `Hand`) across all hand-keyed clips.
      - Symmetric leg handling (neutralized the old mesh's `-8°` left-leg boost on `light_2`), scaled vertical `Root` offsets (`ronin_leg_len / 0.82`) for T-049's `1.08x` leg stretch, and enhanced plantarflexion on `light_1`/`light_2` kicking feet so the longer tabi boots point cleanly along the instep.
      - Added per-family finger poses across all 30 finger bones (open martial palms for `gp_*`, shinobi hand seals for `weave`/`twin_weave`, fists for strikes/kicks, relaxed guard for locomotion).
      - Mapped authored secondary cloth motion onto Ronin's 4 scarf pennons and 15 skirt panels.
      - Solved `mocap_light_1` and `mocap_cross_r` directly onto the Ronin skeleton via `retarget.MocapClip` and regenerated `game/render/mocap_reference/{mocap_light_1,mocap_cross_r}.json` to match Ronin's hip height and leg length.
  - **Materials & cloth (`shinobi_nature_renderer.gd`, `shinobi_cloth_springs.tres`)**:
    - Preserved GLB `albedo_texture` on `StylizedMaterial` with brightened nature tinting so wave-brocade patterns stay legible across Ember, Tide, and Spark.
    - Mapped Ronin's 15 material slots onto `Nature` colors while keeping `skin` and `hair` natural.
    - Updated `shinobi_cloth_springs.tres` and `test_cloth_springs.gd` to Ronin's 4 scarf pennons (`Ash/Sable/Madder/Smoke pennon.01..03`) and 4 front/back outer robe skirt panels (`Over robe 01/02/07/08.01`).
    - Updated `test_melee_exchanges.gd` to resolve `outer_robe` with a `Cloak` fallback.
  - **Verification**:
    - `godot --headless --path game --import` succeeded cleanly (extracted the 2 wave-brocade PNGs + `.import` files next to `shinobi_mage.glb`).
    - `godot --headless --path game -s addons/gut/gut_cmdln.gd -gexit`: **183/183 passed** (15,107 asserts).
    - Visually checked `shinobi_render_test.tscn` (Ember/Tide/Spark), `shader_lab.tscn` (fluid combat `idle` + `gp_opening_palm`, Wind Step `light_1`/`light_2`/`light_3`, `charged_heavy`, `weave`, `run`, `gp_piercing_palm`, `mocap_light_1`), and `arena_main.tscn` (main game courtyard + HUD + enemies).
