# T-009: Render Phase 1, foundation

- **Owner:** gemini
- **Status:** in-progress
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

- [ ] `PixelRenderController`, `PixelCameraController` and `VisualStyleProfile` exist (typed,
      with `class_name`).
- [ ] The logical camera rig is separate from the snapped render camera. Simulation positions
      are never quantized.
- [ ] `render/render_test.tscn` contains primitives plus a placeholder capsule mage with a cone
      hat, and a script that pans the camera.
- [ ] No shimmer while panning. Attach a GIF or before/after screenshots in the notes.
- [ ] Internal resolution is configurable from the profile at runtime.
- [ ] The arena and player are not modified. T-005 will adopt `PixelCameraController`.

## Notes

- 2026-11-27: Implemented `VisualStyleProfile`, `default_visual_style_profile.tres`,
  `PixelRenderController`, `PixelCameraController`, `RenderTestController`, and isolated test
  scene `game/render/render_test.tscn`. Pending Godot 4.7 `--import` check and snapping
  before/after screenshot capture.
