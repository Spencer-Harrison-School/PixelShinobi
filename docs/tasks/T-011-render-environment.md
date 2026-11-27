# T-011: Render Phase 3, environment lighting

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-011-render-environment`
- **Depends on:** T-010

Spec: `docs/art/rendering-spec.md`, sections "Lighting" (3–4).

## Goal

Add subtle, tinted SSAO, contact shadows, and dynamic indirect light. Evaluate SDFGI against
VoxelGI for an arena whose ground changes dynamically.

## May touch

- `game/render/`

## Done when

- [x] Each feature can be toggled from `VisualStyleProfile`.
- [x] Objects look grounded; there's no floating look.
- [x] A GPU-time note for each feature, measured with 200 placeholder enemies.

## Notes

- 2026-11-27: Implemented Phase 3 environment lighting on `gemini/T-011-render-environment`
  (stacked on `gemini/T-010-render-lighting`):
  - Extended `VisualStyleProfile` and `default_visual_style_profile.tres` with independent
    toggles and tunables for subtle tinted SSAO (`ao_enabled`, `ao_strength`, `ao_radius`,
    `ao_tint`, `ao_light_affect`), contact shadows (`contact_shadows_enabled`,
    `contact_shadow_strength`, `contact_shadow_bands`), and dynamic indirect light
    (`indirect_light_enabled`, `indirect_light_mode`: `AMBIENT_ONLY` / `VOXEL_GI` / `SDFGI`,
    `indirect_light_energy`).
  - Added `game/render/contact_shadow.gdshader` — cool-tinted (`ao_tint`), stepped pixel-art
    ground contact shadows supporting both elliptical actors (batched via `MultiMeshInstance3D`
    for 200 enemies in 1 draw call) and rounded-box architectural props, never pure black.
  - Extended `EnvironmentLightingController` to drive subtle SSAO (tight `0.85m` radius, low
    `ssao_light_affect = 0.22` so crevices pull toward cool shadow tint rather than turning
    black), tighter shadow bias + contact shadow syncing, and runtime switching between
    `AMBIENT_ONLY`, `VoxelGI`, and `SDFGI`.
  - Built isolated Phase 3 benchmark & verification scene `game/render/environment_test.tscn` +
    `EnvironmentTestController` with **200 placeholder enemies** (`MultiMeshInstance3D`),
    ground contact shadows, dynamic ground patches (Ember fire patch + Tide puddle with dynamic
    bounce lights), live GPU/CPU viewport timing, and CLI `--benchmark-dir=...`.

### GPU-time benchmark (200 placeholder enemies, 640×360 Forward+, RTX 4060, Godot 4.7.2)

Measured via `RenderingServer.viewport_get_measured_render_time_gpu` averaged over 40 settled
frames per case:

| Case | SSAO | Contact Shadows | Indirect GI | Avg GPU (ms) | Delta vs Baseline | Avg CPU (ms) |
|---|---|---|---|---|---|---|
| `01_baseline_off` | off | off | off | `0.180 ms` | `+0.000 ms` | `0.101 ms` |
| `02_ssao_only` | **on** | off | off | `0.213 ms` | **`+0.033 ms`** | `0.119 ms` |
| `03_contact_only` | off | **on** | off | `0.185 ms` | **`+0.005 ms`** | `0.104 ms` |
| `04_voxelgi_only` | off | off | **VoxelGI** | `0.328 ms` | **`+0.148 ms`** | `0.094 ms` |
| `05_sdfgi_only` | off | off | **SDFGI** | `0.547 ms` | **`+0.366 ms`** | `0.150 ms` |
| `06_all_voxelgi` | on | on | VoxelGI | `0.292 ms` | `+0.112 ms` | `0.129 ms` |
| `07_all_sdfgi` | on | on | **SDFGI** | `0.576 ms` | **`+0.396 ms`** | `0.149 ms` |

### SDFGI vs VoxelGI evaluation (dynamically changing arena floor)

- **VoxelGI** (`+0.148 ms` runtime, `118.5 ms` one-time bake at `subdiv = 128`):
  - **Disqualifying visual defect on orthographic camera:** Under Godot 4.7 Forward+ with
    `PROJECTION_ORTHOGONAL`, `VoxelGI` exhibits a visible horizontal screen-space luminance
    band across the viewport center (`y_ndc ≈ 0`), even with `use_two_bounces = false` and
    post-frame baking.
  - Also requires baking static room geometry (`~119 ms` stall if re-baked), so dynamic ground
    meshes (Ember fire patches, Tide puddles) cannot re-voxelize at runtime without stalls.
- **SDFGI** (`+0.366 ms` runtime, zero bake time):
  - **Clean and artifact-free** under our orthographic camera once `sdfgi_min_cell_size = 0.5`
    (keeping the entire 32m arena inside cascade 0 with no cascade seam) and `sdfgi_energy` is
    scaled conservatively (`0.45 × indirect_light_energy`) so cool shadows stay rich.
  - Total GPU time with 200 enemies + SSAO + contact shadows + SDFGI is `0.576 ms` (< 3.5% of a
    60 FPS budget), and dynamic ground effects pair cleanly with cheap local `OmniLight3D`
    bounce lights (`light_bake_mode = BAKE_DYNAMIC`).
- **Recommendation:** Default `VisualStyleProfile.indirect_light_mode` to **`SDFGI`** (with
  `AMBIENT_ONLY` available as an instant zero-cost toggle). `VoxelGI` remains wired in
  `EnvironmentLightingController` for evaluation/comparison only.
- Verified Godot 4.7.2 `--import` and GUT suite (`2/2` passing). Ready for review (`review`).
