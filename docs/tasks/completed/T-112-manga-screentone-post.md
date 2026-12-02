# T-112: Manga screentone post-process as the default style

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-112-manga-screentone`
- **Depends on:** none

## Goal

Apply the human-supplied manga screentone post-process shader (MIT, GameShipKit) to the world render. It gives flat tone bands, screentone dots in dark areas and ink outlines. It is on by default, tunable from `VisualStyleProfile`, and toggleable in the Shader Lab and the arena's visual settings.

## May touch

- `game/render/shaders/manga_screentone_post.gdshader` (new)
- `game/render/pixel_render_controller.gd`, `game/render/visual_style_profile.gd`
- `game/render/shader_lab_controller.gd` (toggle), `game/ui/visual_settings_panel.gd` (arena toggle)
- `game/tests/` and generated `.uid` files
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`

## Done when

- [x] The shader runs on the world SubViewport at internal resolution, so the dots sit on the pixel grid and the native-resolution UI is untouched.
- [x] It is on by default for both the arena and the Shader Lab, and its parameters live on `VisualStyleProfile`.
- [x] Shader Lab and arena (F2) toggles turn it on and off live.
- [x] Tests cover the default, the toggle and the profile hookup. Full GUT and import pass. Shader Lab and arena captures are provided.

## Notes

- Requested by the human on 2026-12-01. Decision 49 records the departure from the locked rendering spec.

## Outcome (claude, 2026-12-01)

- **Where it runs:** `PixelRenderController` builds a CanvasLayer (layer 100) holding a full-rect `ColorRect` with `render/shaders/manga_screentone_post.gdshader`, inside the world SubViewport. It tones the 3D render at internal resolution, so the dots sit on the pixel grid and the native UI is untouched. The layer is added deferred, because the Lab assigns its profile while the viewport is still adding children.
- **Shader:** the pasted MIT shader with its license kept, plus two additions:
  - `pixel_scale` keeps cells and outlines the same logical size under 2x supersample.
  - `tone_strength` blends the paper toning over the original image instead of replacing it.
- **Default look:** the human asked for a much more subtle look. With the stock values, our dark scenes fell almost entirely under the dot threshold and became a coarse checkerboard. The profile defaults are therefore the "s1" tuning: `tone_strength` 0.25, `keep_color` 0.8, 4 tone steps, 3 px dots only below brightness 0.18 at strength 0.35, and outlines at 0.35 strength above a 0.3 threshold. The stock values are listed in the profile comment.
- **Settings:** every parameter is an exported `VisualStyleProfile` field (group "Manga Screentone (T-112)") and updates live.
- **Toggles:**
  - Shader Lab: "Manga Screentone (T-112)" in RENDER EXPERIMENTS.
  - Arena F2: a "MANGA SCREENTONE (T-112)" section.
- **Captures:** `tests/capture_t112_screentone.gd` (supports `--variant=name:prop=value,...`). Output is in `C:/Users/Spenc/Projects/PixelMages-T112-captures`, with sheets in `sheets/` (`*_subtle.png` compares off, s2, s1 and s3).
- **Tests:** `tests/render/test_screentone.gd` (5 tests). The full GUT run passes 530/530 and the import is clean. The "freed object" errors from `WaterPrisonShape` and `StormRushShape` also happen on `main`.
- **Needs:** independent review and the human's sign-off on the default strength.

## Closeout (2026-12-02)

- Merged to `main` on 2026-12-01 (`4bc66c9`). The human has signed off on the subtle "s1" default strength.
