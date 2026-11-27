# T-012: Render Phase 4, illustrative edges, rim and specular

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-012-render-edges`
- **Depends on:** T-010

Spec: `docs/art/rendering-spec.md`, sections "Edges" and "Rim lighting and materials".

## Goal

Build an `EdgePass` post-process: linearized depth plus normal-roughness edges, classified into
convex-lit, convex-away, concave and silhouette, and colored from material tints. Add narrow rim
lighting and quantized specular to `StylizedMaterial`.

## May touch

- `game/render/`

## Done when

- [x] Edges are 1 internal pixel thick. No edges from background pixels. Materials can opt out.
- [x] No pure black or white defaults.
- [x] Readability check with a full room of enemies (and the Shinobi Mage) is in the notes.

## Notes

- 2026-11-27: Implemented Phase 4 illustrative edges, rim lighting, and quantized specular on
  `gemini/T-012-render-edges` (stacked on `gemini/T-011-render-environment`):
  - `game/render/edge_pass.gdshader` + `game/render/edge_pass.gd` (`EdgePass` extending
    `MeshInstance3D`): fullscreen post-process inside the internal `640×360` SubViewport so
    all edges are exactly **1 internal pixel thick**.
    - Reconstructs view-space positions via `INV_PROJECTION_MATRIX` (Reverse-Z safe for both
      orthographic and perspective cameras) and samples Forward+ `hint_depth_texture` and
      `hint_normal_roughness_texture`.
    - Classifies edges into **Silhouette** (closer foreground pixel only, 1px thick),
      **Concave** (shadow accent along wall/floor and actor/floor creases), **Convex-Lit**
      (warm highlight on lit side of corners), and **Convex-Away** (subtle dark accent on
      shaded corners).
    - Background pixels (`raw_depth <= 0.00005` in Reverse-Z) never produce edges.
    - Materials opt out cleanly by setting `StylizedMaterial.edge_strength = 0.0` (encoded in
      the normal-roughness buffer alpha channel sentinel `< 0.025`, used by `emissive_spell`,
      `emissive_eyes`, and ground fire patches).
    - All edge tints derive from the shaded material color with colored cool/warm tints
      (`edge_shadow_tint = (0.36, 0.42, 0.62)`, `min_outline_color = (0.08, 0.09, 0.16)`,
      `edge_highlight_tint = (1.18, 1.12, 0.96)`); no pure black or white defaults.
  - Updated `game/render/lighting_ramp.gdshader`, `game/render/stylized_material.gd`, and
    `game/render/visual_style_profile.gd` with:
    - Narrow, restrained rim lighting: `step(rim_threshold, pow(1 - N·V, rim_power)) * N·L`
      scaled by `VisualStyleProfile.rim_strength` (`0.15` default) and toggled via `rim_enabled`.
    - Quantized specular: `step(threshold, pow(N·H, shininess))` with discrete
      `specular_band_count` bands (matte cloth stays 0; metallic brass/elites get 3 crisp
      bands), toggled via `VisualStyleProfile.specular_enabled`.
  - Built isolated full-room readability test scene `game/render/edges_test.tscn` +
    `EdgesTestController` featuring `shinobi_mage.glb`, 36 room enemies (grunts + metallic
    elites), stone room walls against background void, and opted-out emissive spell orb,
    glowing eyes, and Ember fire patch (`[E]` Edges, `[R]` Rim, `[Q]` Specular, `[D]` Debug
    Edge Classes).

### Full-room readability & GPU check (36 enemies + Shinobi Mage, 640×360 Forward+, RTX 4060)

- **Readability:** Visually verified in Forward+ captures (and class-overlay debug pass):
  - The Shinobi Mage silhouette pops immediately from the center of 36 surrounding enemies via
    1px colored outlines, subtle hooded/shoulder rim highlights, and crisp opted-out golden
    eyes.
  - Overlapping grunt/elite clusters stay cleanly separated by 1px silhouette outlines without
    cluttering the 640×360 pixel grid.
  - Room walls show crisp 1px warm convex top edges and 1px cool concave floor-seam creases;
    the background void outside the walls has zero edge pixels; the glowing spell orb,
    Shinobi eyes, and Ember fire patch cleanly opt out with zero edge pixels.
  - Metallic elites and the brass orb display clean 3-band quantized specular glints while
    cloth surfaces stay matte.
- **GPU cost (averaged over 30 settled frames):**
  - Phase 3 baseline (`Edges/Rim/Spec OFF`): `0.530 ms`
  - Phase 4 full (`Edges/Rim/Spec ON`): `0.626 ms` (**`+0.095 ms`** delta)
- Verified Godot 4.7.2 `--import` (all new `class_name` scripts registered, `.uid` files
  committed) and GUT suite (`2/2` passing). Ready for review (`review`).
