# T-073: Stepped lighting, edge highlights, and fireflies

- **Owner:** gemini
- **Status:** todo
- **Branch:** `gemini/T-073-pixel-lighting-fireflies`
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

## Done when

- [ ] The lighting test shows distinct, tunable direct-light bands with warm highlights and cool shadows. Indirect lighting stays smooth.
- [ ] The existing edge pass gives lit convex edges a restrained one-internal-pixel highlight. Changing key-light direction moves the highlights, while background pixels and opted-out materials avoid false highlights.
- [ ] Sparse fireflies drift and pulse in the scene. Their cores read as crisp pixels and their halo size, intensity, and banding are independently tunable. The fireflies and edge treatment can be toggled for comparison. Any local lighting uses a bounded budget and can be disabled.
- [ ] If the effect uses a prerendered atlas, verify seamless spatial tiling and temporal looping. Use world-aligned sampling, nearest filtering, and a masked or density-controlled distribution suited to the scene. The reference's 128 × 128 frames, 64-frame loop, and 30 fps are starting points.
- [ ] The logical camera follows continuously. Its orthographic render camera snaps at internal resolution, while overscan lets the nearest-neighbor presentation shift by the snap residual at display-pixel precision. At supported integer scales, slow pans show subpixel motion without exposed borders, visible shimmer, or HUD drift.
- [ ] Run Godot headless import and GUT. Check the scene in Forward+ with a stationary camera, a slow pan on both screen axes, and changes to key-light direction. Check resize behavior and record the GPU timing impact of fireflies and edge highlighting where measurements are available.

## Notes

- 2026-11-29 (codex): Opened from the supplied orthographic particle and stepped-lighting reference. The initial showcase is the existing isolated lighting test scene. Keep lighting and edges in the current Godot pipeline. Use the reference's bounded light-volume and looping texture ideas where they fit the effect.
