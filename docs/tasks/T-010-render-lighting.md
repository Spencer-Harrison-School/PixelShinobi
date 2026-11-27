# T-010: Render Phase 2, artistic lighting

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-010-render-lighting`
- **Depends on:** T-009

Spec: `docs/art/rendering-spec.md`, sections "Lighting" (1–2) and "Rim lighting and
materials" (material parameters only).

## Goal

Build `StylizedMaterial` with a ramp-lighting shader, plus `EnvironmentLightingController`:
warm key light, hemispherical ambient, quantized direct light, smooth indirect light, and a
quantized shadow penumbra.

## May touch

- `game/render/`
- `art/palettes/`

## Done when

- [x] Ramp textures are swappable per material, and band thresholds are exported.
- [x] Shadows tint cool and highlights warm. Shadowed areas keep their material identity.
- [x] Cloth (poncho, scarf) and emissive (spell, eyes) presets exist.
- [x] Before/after screenshots under 3 light directions are in the notes.

## Notes

- 2026-11-27: Implemented Phase 2 artistic lighting on `gemini/T-010-render-lighting` (branched
  from `gemini/T-009-render-foundation`):
  - `game/render/lighting_ramp.gdshader` + `game/render/stylized_material.gd` (`StylizedMaterial`
    extending `ShaderMaterial`): swappable 1D `ramp_texture`, exported `band_thresholds`
    (default `0.15 / 0.35 / 0.60 / 0.85`), runtime `direct_light_bands` override from
    `VisualStyleProfile`, cool `shadow_tint` / warm `highlight_tint`, independent quantized
    shadow penumbra (`quantize_shadow_penumbra`, `shadow_penumbra_bands`), HDR `emission`, and
    all Phase 4 material parameter hooks (`roughness`, `metallic`, `specular_band_count`,
    `specular_intensity`, `edge_strength`, `rim_strength`).
  - `game/render/hemispherical_sky.gdshader` + `game/render/environment_lighting_controller.gd`
    (`EnvironmentLightingController`): warm key `DirectionalLight3D` with tight orthogonal
    shadow bounds, smooth hemispherical ambient sky (`mix(ground, sky, y*0.5+0.5)`) with subtle
    warm ground bounce, fixed-exposure linear ACES tone mapping, and live `VisualStyleProfile`
    propagation to all `StylizedMaterial` instances without shader recompilation.
  - Swappable 1D ramp textures in `game/render/ramps/` (`ramp_default_warm_cool.tres`,
    `ramp_cloth_soft.tres`, `ramp_stone_crisp.tres`, `ramp_warm_metal.tres`) documented in
    `art/palettes/lighting_ramps.json`.
  - Material presets in `game/render/materials/`: cloth (`cloth_poncho.tres`,
    `cloth_scarf.tres`), emissive (`emissive_spell.tres`, `emissive_eyes.tres`), and showcase
    environment materials (`arena_floor.tres`, `stone_architecture.tres`,
    `terracotta_block.tres`, `moss_column.tres`, `brass_accent.tres`).
  - Isolated Phase 2 test scene `game/render/lighting_test.tscn` + `LightingTestController`
    with live Before/After toggle (`[B]`), 3 key light directions (`[1/2/3]`), penumbra toggle
    (`[P]`), runtime ramp swap (`[T]`), and CLI capture (`--capture-dir=...`).
- 2026-11-27: Verified Godot 4.7.2 `--import` (all new `class_name` scripts registered, `.uid`
  files committed) and GUT suite (`2/2` passing).
- 2026-11-27: Before/after comparison renders saved under `art/palettes/t010/`:
  - `art/palettes/t010/lighting_before_after_3_directions.png` — Before (Standard PBR) vs After
    (Stylized Ramp + Hemispherical Ambient) across 3 light directions (Front-Left Afternoon,
    Low Side-Right, Back-Rim Key). Shaded faces shift cool and retain full material identity
    (most visible under Light 3 back-lighting, where Standard PBR crushes faces to black).
  - `art/palettes/t010/penumbra_comparison.png` — Smooth vs 2-band quantized shadow penumbra
    (independent of the `N·L` lighting ramp).
  - `art/palettes/t010/light_1_after_window.png` — Full 1920×1080 window render (640×360
    internal nearest upscale + native-resolution HUD).
  - Ready for review (`review`).
