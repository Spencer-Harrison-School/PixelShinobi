# T-025: Render pipeline review fixes (T-009..T-012, T-019)

- **Owner:** gemini
- **Status:** done
- **Branch:** `gemini/T-025-render-review-fixes`
- **Depends on:** T-009, T-010, T-011, T-012, T-019

## Goal

Resolve all Critical, Major, and Minor findings from the independent render stack review:
1. Fix `EdgePass` render priority (`-100`) and non-edge pixel `discard` so contact shadows and
   transparent VFX are never overwritten.
2. Fix `EdgePass` concave crease tie-breaker so concave edges are strictly 1 internal pixel
   thick; guard `decode_normal` against zero-length vectors; expose `min_outline_color`.
3. Fix `lighting_ramp.gdshader` non-directional lights: gate on `ndotl > 0.0` (no backface
   lighting leak) and keep local radial distance attenuation smooth (no concentric rings).
4. Keep `StylizedMaterial.apply_profile()` non-destructive (private profile fields, honoring
   per-material `quantize_shadow_penumbra` opt-out and avoiding `@tool` `.tres` mutation) and
   make uniform syncing granular per setter.
5. Split `lighting_ramp_double_sided.gdshader` (`double_sided` toggle on `StylizedMaterial`) so
   only double-sided assets (`shinobi_mage.glb`) disable backface culling.
6. Fix `ShinobiNatureRenderer` re-bind safety, partial-`Nature` original-color restoration,
   and `_exit_tree()` signal cleanup across all render controllers; duplicate shared profiles in
   test scenes; export SSAO/GI tunables; decouple `contact_shadows_enabled` from directional
   shadow bias.
7. Capture and commit T-019's 35° before/after comparison screenshots at 320×180 and 640×360
   under `art/renders/t019/` (and refresh T-010 screenshots after the local-light fix).

## May touch

- `game/render/`
- `art/renders/t019/`
- `art/palettes/t010/`

## Done when

- [x] `EdgePass` preserves `ContactShadows` and transparents; concave creases are 1px thick.
- [x] Local lights do not illuminate backfaces and have smooth radial falloff.
- [x] `StylizedMaterial.apply_profile()` preserves per-material penumbra opt-outs without
      mutating `.tres` exports.
- [x] Double-sided culling is opt-in (`double_sided = true`), keeping enclosed meshes culled.
- [x] T-019 35° before/after renders (320×180 and 640×360) are committed in `art/renders/t019/`.
- [x] Godot 4.7.2 `--import` and all GUT tests pass.

## Notes

- 2026-11-27: Resolved all Critical, Major, and Minor findings from the independent render
  pipeline review:
  - `EdgePass` moved to `render_priority = -100` with `discard` on non-edge pixels; concave
    crease tie-breaker made mutually exclusive (strictly 1px); `decode_normal` guarded;
    `edge_min_outline_color` exposed on `VisualStyleProfile`.
  - `lighting_ramp.gdshader` now gates non-directional (`OmniLight3D`/`SpotLight3D`) diffuse
    on `ndotl > 0.001` with smooth radial `ATTENUATION`, and restores backface culling by
    default while splitting `lighting_ramp_double_sided.gdshader` for opt-in `double_sided`.
  - `StylizedMaterial.apply_profile()` uses private runtime override fields with granular
    per-setter uniform updates, preserving per-material penumbra opt-outs without mutating
    shared `.tres` files in `@tool` mode.
  - `ShinobiNatureRenderer` safely restores originals before re-binding, restores original slot
    colors on partial `Nature`s, and opts into `double_sided = true` for `shinobi_mage.glb`.
  - All render controllers disconnect signals in `_exit_tree()`, test controllers duplicate
    `VisualStyleProfile`, SSAO/GI tunables are exported on `VisualStyleProfile`, and
    `contact_shadows_enabled` is decoupled from directional shadow bias.
  - Committed 35° before/after comparison sheets in `art/renders/t019/`
    (`shinobi_before_after_640x360.png`, `shinobi_before_after_320x180.png`) and refreshed
    `art/palettes/t010/` captures. Verified Godot 4.7.2 `--import` and `82/82` GUT tests
    (`260` asserts) passing. Merged into `main` at the human's request.
