# Rendering Spec: 3D Pixel Art

Status: **LOCKED direction** (v0.1, 2026-11-27; status notes refreshed 2026-11-29 in T-077).
This is a condensed, actionable version of the human's "3D Pixel Art: Advanced Lighting and
Rendering Guide". Numbers are starting points; the human tunes them.

**Where to check render work:** the Shader Lab (`tools/launch_shader_lab.ps1`) for shaders,
materials, natures and the model up close, and the arena (`rooms/arena_main.tscn`, F2 visual
settings) for a full room at gameplay zoom. The old isolated test scenes (render, lighting,
environment, edges, shinobi render) were removed in T-077 (decision 41). Comparison toggles
belong in the Shader Lab or the arena's visual settings panel.

**Guiding principle:** *Lighting should be sophisticated, but its visual representation should be
simplified.* Use Godot's real lighting (shadows, GI, SSAO, fog), and restyle how it's
*displayed*. Don't rebuild the lighting engine.

## Project-wide settings

- Renderer: **Forward+**.
- Disabled: TAA, MSAA, FXAA, motion blur, depth of field, bilinear final upscale. These can
  come back only selectively and deliberately.
- Internal resolution: **640×360** baseline, configurable. Upscale with nearest-neighbor at
  integer scale.
- The UI renders at **native** resolution, on top of the upscaled world.
- HDR is linear throughout. Tone-map once at the end. Exposure is fixed or changes slowly
  (no fast auto-exposure).

## Camera (pairs with the design's fixed camera)

- **Orthographic**, fixed pitch of 30–45°, and **no rotation in v1** (this matches the design
  pillar). Zoom uses the orthographic size, in discrete steps only, if zoom is used at all.
- **Pixel snapping:** the gameplay `CameraRig` (logical position) is separate from the snapped
  render camera.
  - Pixel size = `ortho_size / viewport_height`.
  - Project the position onto the camera's right and up axes, round to the pixel size, and
    apply the difference.
  - Simulation positions are never quantized.
- **Sub-pixel compensation** (done, T-073): keep the snap residual and shift the upscaled image
  at display precision, with overscan (`pixel_presentation.gdshader`).
- Current pitch: the profile default is 35°; the arena uses 45° (T-027).

## Lighting

1. **Color-ramp lighting.** `N·L` samples a per-material ramp texture (deep shadow → shadow →
   midtone → light → highlight) instead of just changing brightness.
   - Shadows shift cool and highlights shift warm.
   - Starting band thresholds: 0.15 / 0.35 / 0.60 / 0.85, configurable per material.
2. **Warm and cool environment.** Warm key light; hemispherical ambient
   (`mix(ground, sky, n.y*0.5+0.5)`); subtle ground bounce.
   - **Quantize direct light hard; keep indirect light smooth.**
3. **Shadows.**
   - Stable directional shadow maps, with tight distance and controlled filtering.
   - Subtle SSAO that tints rather than blackens.
   - Contact shadows.
   - The penumbra is optionally quantized into 2–3 bands, *independently* of the lighting
     ramp.
4. **Indirect light.** Start with hemispherical ambient plus probes. Our rooms change
   dynamically (puddles, fire), so prefer dynamic GI (SDFGI or VoxelGI) over baked lightmaps.
   Evaluate the cost.

## Edges

A post-process using the depth buffer and Forward+ normal-roughness buffer, at 1 internal
pixel thick.

- Depth edges: compare **linearized** depth (account for reverse-Z).
- Normal edges: `1 - dot(n_center, n_neighbor)` above a threshold.
- **Classify the edge** using reconstructed positions:

  | Edge | Treatment |
  |---|---|
  | Convex, lit | Highlight |
  | Convex, away from light | Subtle or dark |
  | Concave | Shadow accent |
  | Silhouette | Colored outline |

- Edge colors come from the material's colors (shadow tint ↔ highlight tint). Never pure
  black or white by default.
- Suppress insignificant or small edges. Background pixels never produce edges. Materials can
  opt out.

## Rim lighting and materials

- Rim: `step(threshold, pow(1-N·V, p)) * N·L`. Narrow and restrained, not applied everywhere.
- `StylizedMaterial` parameters:
  - base color
  - ramp
  - shadow tint
  - highlight tint
  - roughness
  - metallic
  - specular band count and intensity
  - edge strength
  - rim strength
  - emission color and intensity
- Quantized specular: `step(threshold, pow(N·H, shininess))`.
- Material presets:
  - stone
  - metal
  - wood
  - glass
  - organic (cloth, enemies)
  - emissive (spells!)

## Atmosphere, bloom, grading

- Distance fog (`1 - e^(-ρd)`) plus height fog, using colors from the environment palette.
  Volumetrics are optional.
- **Selective bloom** only above an HDR threshold. This is ideal for spell emission.
- **Color-grading LUT** per environment preset (warm afternoon, sunset, night…). Use
  restricted per-material palettes; the global palette map is optional, not a hard 16/32
  colors.
- **Dithering:** ordered 4×4 Bayer (or blue noise for fog and transparency).
  - Apply it at internal resolution, selectively (penumbras, fog, gradients, transparency).
  - The pattern is stable. It's never re-randomized per frame.

## Textures, transparency, VFX

- Use coherent pixel clusters, not per-pixel noise. Separate detail into large, medium and
  small scales.
- Use nearest filtering for authored pixel textures, but keep mipmaps where scale varies.
- Particles and spell VFX render into the **same internal pixel grid**. They use stepped or
  dithered alpha and receive lighting where appropriate. Transparent materials get a dedicated
  path, because screen-space edges and fog skip them.

## Central config: `VisualStyleProfile` (Resource)

Starting values:

| Parameter | Value |
|---|---|
| Internal resolution | 640×360 |
| Direct light bands | 4 |
| Ambient | 30% |
| Edge highlight | 45% |
| AO | 25% |
| Rim | 15% |
| Fog | 10% |
| Bloom | 15% |
| Dither | 10% |
| Camera snap | on |

Every expensive feature can be toggled independently. Changes apply at runtime without
recompiling shaders.

## Modules (`game/render/`)

| Module | Responsibility |
|---|---|
| `PixelRenderController` + `pixel_presentation.gdshader` | SubViewport, internal resolution, integer upscale, sub-pixel shift |
| `PixelCameraController` | Ortho camera, snapping, zoom steps (`ShaderLabCamera` extends it) |
| `StylizedMaterial` + `lighting_ramp*.gdshader` + `ramps/` | Stepped ramp lighting, rim, specular |
| `EnvironmentLightingController` | Key, sky and ground colors, Environment settings, feature toggles |
| `EdgePass` | Edge detection + classification + shading, lit-edge highlights |
| `magical_mist`, `stylized_water`, `screen_space_distortion` shaders | Atmosphere (T-026) |
| `PixelFireflies` (`fireflies/`) | Pixel fireflies with stepped halos and a budget of real point lights (T-073) |
| `ShinobiNatureRenderer` | Colors every material slot of the model from the `Nature` |
| `ImpactFeedback` + `impact_burst`/`impact_style` shaders + `CombatFeedbackProfile` | Hit flash, ink hit-splat, shake and rumble per reaction class (T-064) |
| `ShaderLabController` (+ review, combat preview, hot reloader) | The Shader Lab |
| `VisualStyleProfile` | The config resource above |

## Phases

| Phase | Content | Task |
|---|---|---|
| 1. Foundation | Ortho, low-res viewport, nearest upscale, snapping | T-009 (done) |
| 2. Artistic lighting | Ramps, warm and cool, hemispherical ambient, quantized shadows | T-010 (done) |
| 3. Environment | AO, contact shadows, indirect light | T-011 (done) |
| 4. Illustrative | Edge classification, rim, material specular | T-012, T-025 (done) |
| 5. Atmosphere | Fog, mist, water, distortion, HDR emission, bloom, toggles | T-026 (done) |
| 5b. Pixel lighting | Stepped direct bands, lit-edge highlight, fireflies, sub-pixel camera | T-073 (done) |
| 6. Finishing | LUT grading, dithering, texture clusters, transparent/VFX path | not started |
| 7. Advanced | Temporal stability, texel splatting | experimental |

Nature colors: Spark (lightning) is **violet** everywhere, VFX included (T-058).

## Quality checklist (every render task's review)

- Shadowed surfaces keep their color and material identity.
- Objects feel grounded (contact shadows and AO).
- Edges respond to geometry and light.
- Materials stay distinguishable at low resolution.
- **No shimmer while the camera moves** (critical).
- Dithering has no temporal noise.
- Bloom doesn't wash out the image.
- VFX match the opaque style.
- Each feature can be toggled.
- GPU time is profiled per feature.
- **Gameplay readability with a full room of enemies, taijutsu hits and spell VFX on screen beats prettiness.**
