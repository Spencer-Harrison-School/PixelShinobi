# T-026: Atmospheric Lighting, Water/Mist/Distortion Shaders & Toggleable Visual Settings

- **Owner:** gemini
- **Status:** done
- **Depends on:** T-009, T-010, T-011, T-012, T-019, T-023, T-025
- **Branch:** `gemini/T-026-visual-atmosphere-and-toggles`

## Goal

Elevate the starting combat arena (`game/rooms/arena_main.tscn`) with layered atmospheric 3D pixel-art rendering combining:
- **T3ssel8r's geometry rendering** (pixel-snapped ortho camera, 1px depth/normal edges, quantized direct lighting & penumbra),
- **Songs of Conquest's tactical readability** (uncluttered readable central combat floor with perimeter framing and high figure-ground contrast),
- **The Last Night's urban atmospheric lighting** (twilight key light, moody local lantern/brazier pools, volumetric fog, wet reflective flagstones, restrained HDR bloom, heat-haze distortion).

Every technique must be visibly demonstrated in the starting room and independently toggleable at runtime via an in-scene Visual Settings panel.

## Scope & Files

- `game/project.godot` — volumetric fog volume size & depth (`196`)
- `game/render/visual_style_profile.gd`, `game/render/default_visual_style_profile.tres` — runtime toggle fields for all visual techniques
- `game/render/lighting_ramp.gdshader`, `game/render/lighting_ramp_double_sided.gdshader`, `game/render/stylized_material.gd` — `hue_shift_enabled`, `quantized_lighting_enabled`, `emissions_enabled`, `wet_surfaces_enabled` + procedural wet-stone puddle reflections
- `game/render/stylized_water.gdshader` — color-banded angle/noise water shader + low-octave Perlin noise material
- `game/render/magical_mist.gdshader` — swirling `FogVolume` magical mist shader + noise/gradient material
- `game/render/screen_space_distortion.gdshader` — rising heat-haze / arcane shimmer screen-space distortion shader
- `game/render/environment_lighting_controller.gd` — wire SSAO, SSIL+SDFGI, baked ReflectionProbe/bounce rig, dynamic 3D shadows, SSR, wet surfaces, volumetric fog + mist volumes, distance fog, distortion, emissions, restrained selective HDR bloom, hue-shifted illumination, local lights, and water toggles
- `game/render/materials/` — wet courtyard floor, brazier iron, glowing ember/cyan emissives, stylized water, magical mist, screen-space distortion materials
- `game/rooms/arena_showcase_props.gd`, `game/rooms/arena_main.tscn`, `game/rooms/arena_main.gd` — shrine pillars, arches, water canals, braziers, spirit obelisks, volumetric mist volumes, distortion veils, baked lighting probe/bounce rig, and settings panel binding
- `game/ui/visual_settings_panel.gd`, `game/ui/visual_settings_panel.tscn`, `game/ui/combat_hud.gd` — native-res toggleable Visual Settings panel (`[F2]`) + enemy freeze toggle for inspection
- `game/tests/render/test_visual_atmosphere_toggles.gd` — automated GUT coverage for all visual toggles and shader/environment bindings

## Done when

1. Starting arena visibly showcases SSAO, screen-space distortion, baked lighting/probes, enhanced light sources + GI + SSIL, dynamic 3D shadows, SSR, wet surface reflections, volumetric fog + magical mist `FogVolume`s, stylized color-banded water, HDR emissions + restrained bloom, hue-shifted illumination, and T3ssel8r edges/snapping while keeping Songs of Conquest combat readability.
2. Every technique can be toggled independently at runtime from the `[F2]` Visual Settings panel without recompiling shaders.
3. Godot `--import` succeeds cleanly, all GUT tests pass (including new T-026 toggle tests), and Forward+ captures confirm clear visual differences between all-ON, all-OFF, and individual toggles.

## Notes

- 2026-11-27: Task created from user request; branch `gemini/T-026-visual-atmosphere-and-toggles` created from `main` (`cb0eace`).
- 2026-11-27: Implemented `stylized_water.gdshader`, `magical_mist.gdshader`, `screen_space_distortion.gdshader`, procedural world-space wet flagstone puddles & hue-shift/quantize/emission toggles in `lighting_ramp*.gdshader` + `StylizedMaterial`, expanded `VisualStyleProfile` + `EnvironmentLightingController` (SSAO, SDFGI+SSIL, baked `ReflectionProbe` + static bounce rig, dynamic 3D shadows, SSR, volumetric fog + `FogVolume` mist, distance fog, distortion, water, restrained selective HDR bloom), built Twilight Shrine Courtyard props in `ArenaShowcaseProps` for `arena_main.tscn`, and added native-res `[F2]` `VisualSettingsPanel` (20 live toggles + `All ON`/`All OFF`/`640x360`/`Freeze Foes`).
- 2026-11-27: Verified with Godot 4.7.2 `--import`, `tools/run_tests.ps1` (**14 scripts, 100/100 GUT tests, 441 asserts passed, 0 orphans**), and Forward+ Vulkan captures comparing all-ON, all-OFF, Hue-Shift OFF, SSR+Wetness OFF, Volumetric Mist+Water OFF, and `[F2]` panel open.
