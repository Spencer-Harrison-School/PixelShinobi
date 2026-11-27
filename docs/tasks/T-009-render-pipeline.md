# T-009: Render Phase 1, foundation

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-009-render-foundation`
- **Depends on:** none

Spec: `docs/art/rendering-spec.md`, sections "Project-wide settings", "Camera" and "Modules".

## Goal

Build the pixel-render foundation in an **isolated test scene**:
- a 640×360 SubViewport with nearest-neighbor integer upscale;
- the UI layer at native resolution;
- an orthographic camera at a fixed pitch;
- pixel snapping;
- a `VisualStyleProfile` resource.

## May touch

- `game/render/`
- `art/`

## Done when

- [x] `PixelRenderController`, `PixelCameraController` and `VisualStyleProfile` exist (typed,
      with `class_name`).
- [x] The logical camera rig is separate from the snapped render camera. Simulation positions
      are never quantized.
- [x] `render/render_test.tscn` contains primitives plus a placeholder capsule mage with a cone
      hat, and a script that pans the camera.
- [x] No shimmer while panning. Attach a GIF or before/after screenshots in the notes.
- [x] Internal resolution is configurable from the profile at runtime.
- [x] The arena and player are not modified. T-005 will adopt `PixelCameraController`.

## Notes

- 2026-11-27: Implemented `VisualStyleProfile`, `default_visual_style_profile.tres`,
  `PixelRenderController`, `PixelCameraController`, `RenderTestController`, and isolated test
  scene `game/render/render_test.tscn`.
- 2026-11-27: Merged `main`, ran Godot 4.7.2 `--import` and GUT test suite (`2/2` passing),
  and verified all 4 `render/` `class_name` scripts register cleanly with committed `.uid` files.
- 2026-11-27: Captured Forward+ verification screenshots from `render/render_test.tscn` under
  `art/renders/t009/`:
  - `art/renders/t009/snap_on_full_window.png` — 640×360 internal SubViewport, 3× nearest
    integer upscale to 1920×1080, crisp native-resolution HUD overlay.
  - `art/renders/t009/res_320x180_window.png` — runtime resolution switch to 320×180 (6×
    integer upscale) with native HUD unchanged.
  - `art/renders/t009/snap_before_after_diff.png` — sub-pixel pan frame diff (5× amplified)
    comparing Snap OFF vs Snap ON after integer-shift alignment:
    - Snap OFF: `405` pixels with channel diff > 40 (`max 187`), shimmering on all thin posts,
      diagonal grid lines, primitives, and mage silhouette.
    - Snap ON: `0` pixels with channel diff > 40 (`max 31`, exclusively faint PCF shadow edge
      variance; all geometry edges 100% locked). On a `0.37 px` sub-pixel pan step, `0` pixels
      exceed diff 15 (`99.998%` identical).
  - Ready for review (`review`).
