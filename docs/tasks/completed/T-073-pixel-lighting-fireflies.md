# T-073: Stepped lighting, edge highlights, and fireflies

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-073-pixel-lighting-fireflies`
- **Depends on:** T-009, T-010, T-012, T-025

## Goal

Update the existing lighting test scene with stepped direct lighting, light-facing pixel edges, and drifting fireflies with stepped halos. Add subpixel camera compensation to the orthographic pixel-render pipeline and demonstrate it during the scene's camera pan.

## May touch

- `game/render/lighting_test.tscn`, `game/render/lighting_test_controller.gd`
- `game/render/lighting_ramp*.gdshader`, `game/render/stylized_material.gd`, `game/render/ramps/`
- `game/render/edge_pass.gd`, `game/render/edge_pass.gdshader`
- `game/render/pixel_camera_controller.gd`, `game/render/pixel_render_controller.gd`, and a presentation shader if needed
- `game/render/visual_style_profile.gd`, `game/render/default_visual_style_profile.tres`
- `game/render/fireflies/` for the effect and its runtime assets, `art/fireflies/` for any source art or atlas generator
- Render tests under `game/tests/`, Godot-generated metadata for new files, and this ticket and board

- Scene integration authorized in the follow-up: `game/rooms/arena_main.tscn`, `game/rooms/test_room.*`, `game/actors/enemies/grunt_test_room.tscn`, `game/jutsu/lab/jutsu_lab.gd`, `game/jutsu/lab/training_dummy.gd`, `game/render/*.tscn`, `game/render/render_test_controller.gd`, `game/render/environment_test_controller.gd`, `game/render/edges_test_controller.gd`, `game/render/environment_lighting_controller.gd`, `game/render/shader_lab_input.gd`, `game/render/shinobi_render_test_controller.gd`, `game/debug/combat_animation_lab.gd`, `game/debug/cloth_springs/cloth_springs_lab.gd`, `game/actors/player/model/shinobi_preview.gd`, `game/ui/visual_settings_panel.gd`, and `art/characters/shinobi/preview_animations.gd`.

## Done when

- [x] Standalone 3D gameplay scenes and preview labs share the style and real firefly lighting. Their orthographic views use the shared subpixel camera. Existing diagnostic comparison and capture modes remain usable.

- [x] The lighting test shows distinct, tunable direct-light bands with warm highlights and cool shadows. Indirect lighting stays smooth.
- [x] The existing edge pass gives lit convex edges a restrained one-internal-pixel highlight. Changing key-light direction moves the highlights, while background pixels and opted-out materials avoid false highlights.
- [x] Sparse fireflies drift and pulse in the scene. Their cores read as crisp pixels and their halo size, intensity, and banding are independently tunable. The fireflies and edge treatment can be toggled for comparison. Each demo firefly casts real light on nearby surfaces. The light pool has a configurable budget, and its surface lighting can be disabled independently of the visible fireflies.
- [x] If the effect uses a prerendered atlas, verify seamless spatial tiling and temporal looping. Use world-aligned sampling, nearest filtering, and a masked or density-controlled distribution suited to the scene. The reference's 128 × 128 frames, 64-frame loop, and 30 fps are starting points.
- [x] The logical camera follows continuously. Its orthographic render camera snaps at internal resolution, while overscan lets the nearest-neighbor presentation shift by the snap residual at display-pixel precision. At supported integer scales, slow pans show subpixel motion without exposed borders, visible shimmer, or HUD drift.
- [x] Run Godot headless import and GUT. Check the scene in Forward+ with a stationary camera, a slow pan on both screen axes, and changes to key-light direction. Check resize behavior and record the GPU timing impact of fireflies and edge highlighting where measurements are available.

## Notes

- 2026-11-29 (codex): Opened from the supplied orthographic particle and stepped-lighting reference. The initial showcase is the existing isolated lighting test scene. Keep lighting and edges in the current Godot pipeline. Use the reference's bounded light-volume and looping texture ideas where they fit the effect.
- 2026-11-29 (codex): Took ownership at the human's request. General lighting improvements will go through the shared ramp and edge shaders. The lighting test will demonstrate and compare the changes.

- The scene draws 32 world-space fireflies in one MultiMesh batch. Each firefly drives an unshadowed Forward+ point light with matching motion and pulse. The scene exposes separate controls for halo banding and local light falloff. Press L in the lighting test to compare the surface lighting with the visible fireflies held active. The billboards are generated at runtime, so the atlas checks are inapplicable.
- Key-light captures show lit edges moving with the key. At 2× upscale, the pan stepped one display pixel at a time on both axes while the HUD stayed fixed. The 560 × 320 resize used a stable 560 × 315 world presentation. Camera tests cover overscan, cursor mapping, toggles, and 3× resize.
- Godot 4.7.2 headless import passed and GUT passed all 222 tests. The lighting test and main arena launched in Forward+ on an RTX 4060. The arena's shutdown warning about seven texture RIDs also reproduced on main.
- At 640 × 360 visible internal resolution on the RTX 4060, median GPU time was 3.82 ms with edges only, 3.94 ms with visible fireflies only, and 3.72 ms with fireflies plus their point lights. The feature-off runs ranged from 3.53 to 3.96 ms, which prevented a reliable per-feature cost estimate.


- The rollout was verified in Forward+ across all 13 standalone 3D entry points. Most scenes use a 16-light ambient field, the lighting test uses 32, and the close model preview uses five. The 2D Weave Lab uses its existing UI. The cloth lab retains its native close-up and has a pixel-camera game view.
- Verified through runtime probes that legacy room input, encounter locks and spawns, and Jutsu Lab casts reach the rendered world. Camera comparison captures are all 640 × 360, the animation preview captures death framing, and the cloth lab's frozen pixel comparison reported zero changed pixels. The cloth lab emits a null-material diagnostic only during headless dummy-renderer teardown. Godot import and all 222 GUT tests passed. Independent agent review approved the integration.
