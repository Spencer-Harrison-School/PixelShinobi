# T-087: Pixel-Art Resolution & Advanced Rendering Experiments

- **Owner:** gemini
- **Status:** review
- **Branch:** `gemini/T-087-pixel-render-experiments`
- **Depends on:** none

## Goal

Add `480×270` resolution preset, progressive sharp-bilinear upscaling, and live-toggleable implementations of all four advanced 3D pixel-art techniques—2× supersampled edge-preserving downsampling, stepped character animation (12–15 fps), world/object-space texel lighting snapping, and hybrid native-resolution selective bloom—so the human can test and compare them side-by-side in both the Shader Lab and the Arena (`F2` visual drawer).

## May touch

- `docs/tasks/in-progress/T-087-pixel-render-experiments.md`
- `docs/tasks/README.md`
- `game/render/visual_style_profile.gd`
- `game/render/pixel_render_controller.gd`
- `game/render/pixel_presentation.gdshader`
- `game/render/environment_lighting_controller.gd`
- `game/render/stylized_material.gd`
- `game/render/lighting_ramp.gdshader`
- `game/render/lighting_ramp_double_sided.gdshader`
- `game/render/shader_lab_controller.gd`
- `game/actors/player/player_animator.gd`
- `game/rooms/arena_main.gd`
- `game/ui/visual_settings_panel.gd`
- `game/tests/test_render_experiments.gd` (plus `.uid`)

## Done when

- [x] `480×270` is selectable alongside `640×360` and `320×180` in both the Shader Lab (`F1` / Res button) and the Arena (`F1` / `F2` drawer).
- [x] Sharp-bilinear upscaling fills non-integer display sizes cleanly with sub-pixel camera shift preserved.
- [x] 2× supersampled 3D render with smart edge-preserving / medoid 2×2 downsample toggles live without breaking camera snapping or input coordinate mapping.
- [x] Stepped character animation (default 12 fps) toggles live on the Ronin Shinobi in both the Shader Lab and the Arena without altering gameplay hit/timing windows.
- [x] World/object-space texel snapping toggles live on `StylizedMaterial` shaders (`lighting_ramp.gdshader` and `lighting_ramp_double_sided.gdshader`).
- [x] Hybrid native-resolution selective bloom toggles live (disabling low-res blocky viewport glow and rendering silky native-resolution bloom on `DisplayRect`).
- [x] All toggles are exposed in both the Arena `[F2]` visual drawer and the Shader Lab UI.
- [x] `godot --headless --path game --import` and GUT tests pass cleanly (273/273 passing, 9,974 asserts).
- [ ] Human visual review in Shader Lab and Arena (`F1` / `F2`).

## Notes

- Requested directly by the human in conversation to test all 4 advanced pixel-art rendering methods plus `480×270` / sharp-bilinear on a feature branch.
- Human review outcome: **kept** Sharp-Bilinear Upscale, 2× Supersampled Edge-Preserving Downsample, Texel Grid Light Snapping, and Hybrid Native-Resolution Bloom (all enabled by default in `default_visual_style_profile.tres`, still toggleable in `[F2]` and Shader Lab); **dropped** stepped character animation; set default resolution to **`640×360`** and default zoom (`ortho_size`) to **`9.0`** in both the Shader Lab and the game.
