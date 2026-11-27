# T-009: Render Phase 1, foundation

- **Owner:** gemini
- **Status:** todo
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
