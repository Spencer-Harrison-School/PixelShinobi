# T-019: Shinobi model in the render pipeline + nature colors

- **Owner:** gemini
- **Status:** review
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

- [x] Tide, Ember and Spark swap at runtime on the same model.
- [x] The eyes and the trim glow subtly in the nature's color.
- [x] Before/after screenshots at the 35° camera, at 320×180 and 640×360.

## Notes

- 2026-11-27: Implemented Shinobi Mage render pipeline integration and runtime nature recoloring
  on `gemini/T-019-shinobi-render` (branched from `gemini/T-012-render-edges` with `main`
  merged in for T-002's `Nature` resources):
  - Added `game/render/shinobi_nature_renderer.gd` (`ShinobiNatureRenderer`):
    - Discovers and caches all 12 material slots of `shinobi_mage.glb` (`Cloak`, `Trim`,
      `Scarf`, `ScarfShadeA`, `ScarfShadeB`, `ScarfShadeC`, `Trousers`, `Hood`, `Wraps`,
      `Leather`, `Ink`, `Eyes`) as per-slot `StylizedMaterial` instances (soft cloth ramp on
      garments, metallic ramp + subtle 2-band specular on `Trim`, subtle leather highlight on
      `Leather`, deep shadowed `Ink`, and edge-opted-out HDR emissive `Eyes`).
    - Swaps `Tide`, `Ember`, and `Spark` at runtime on the exact same model instance via
      `apply_nature(nature)` with zero reallocations or shader recompilation.
    - `Eyes` glow brightly (`eye_glow_intensity = 2.8`, opted out of `EdgePass` so tiny eyes
      stay sharp at 320×180 and 640×360) and `Trim` glows subtly (`trim_glow_intensity = 0.65`)
      tinted by `nature.effect_color`.
    - Exposes `get_effect_color()` and `signal nature_applied(new_nature, effect_color)` for
      jutsu VFX integration.
  - Enabled `cull_disabled` in `game/render/lighting_ramp.gdshader` after visual inspection
    caught that `shinobi_mage.glb` uses double-sided/inverted-winding triangles on the hanging
    front scarf ribbons, poncho filigree trim, and right eye (restoring 100% of the model's
    silhouette and details).
  - Updated `slot_colors` (color fields only) in `game/data/natures/ember.tres`,
    `game/data/natures/tide.tres`, and `game/data/natures/spark.tres` to add per-nature
    `Leather` and `Ink` colors so all 12 slots in `Nature.SLOTS` resolve to non-null colors.
  - Built isolated 35° showcase scene `game/render/shinobi_render_test.tscn` +
    `ShinobiRenderTestController` (`[1/2/3]` Tide/Ember/Spark runtime swap, `[B]` Before/After,
    `[R]` 320×180 ↔ 640×360, `[Space]` turntable, plus live `effect_color` chakra orb).
- 2026-11-27: Verified Godot 4.7.2 `--import`, all **64/64 GUT tests** (`195` asserts) passing,
  and Forward+ GPU captures at the 35° camera at both **320×180** and **640×360** across
  Before (raw GLB) and After (Tide, Ember, Spark). All 12 slots bound with `missing_slots=none`
  for every nature; Tide/Ember/Spark read distinctly at both 320×180 and 640×360 with crisp
  glowing eyes, subtly glowing filigree trim, and matching `effect_color` chakra orb.
  - Regenerate screenshots anytime with:
    `godot --path game res://render/shinobi_render_test.tscn -- --capture-dir=<out_dir>`
  - Note: Did not commit screenshot PNGs into `art/` because `art/` is outside this task's
    `May touch` list (`game/render/`, `game/data/natures/`). Ready for review (`review`).
