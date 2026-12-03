# T-121: Soft cel rendering trial

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-121-soft-cel-trial`
- **Depends on:** none

## Goal

Trial the human-selected soft cel look at native resolution with gentle light bands, restrained outlines and a muted Japanese pigment palette. Offer live comparison in the Shader Lab and arena.

## May touch

- `docs/tasks/README.md`, this ticket in todo/in-progress/completed, `docs/decisions.md`
- `game/render/visual_style_profile.gd`, `game/render/soft_cel_visual_style_profile.tres`
- `game/render/pixel_render_controller.gd`, `game/render/pixel_camera_controller.gd`
- `game/render/stylized_material.gd`, `game/render/shinobi_nature_renderer.gd`
- `game/render/lighting_ramp.gdshader`, `game/render/lighting_ramp_double_sided.gdshader`
- `game/render/shader_lab_controller.gd`, `game/render/shader_lab.tscn`
- `game/render/soft_cel_courtyard.gd`, `game/render/soft_cel_capture.gd` and their `.uid` files
- `game/rooms/arena_main.gd`, `game/rooms/arena_main.tscn`
- `game/ui/visual_settings_panel.gd`
- `game/tests/render/test_soft_cel.gd` and `.uid`
- `art/previews/T-121/` for runtime captures

## Done when

- [x] Native rendering follows window resize, maps input correctly and uses crisp antialiasing.
- [x] Soft cel preset has broad softened bands, restrained edges and muted environment materials.
- [x] Both existing scenes start with soft cel and offer a live pixel/soft-cel comparison.
- [x] Import, relevant tests and rendered captures verify both scenes.
- [x] Another agent reviews the change and actionable findings are resolved.
- [x] Record outcome, limitations and decision proposal. Human owns merge.

## Notes

Human chose option A (Soft cel) and explicitly approved implementation and ticket completion on 2026-12-03. Existing character assets are used for this rendering trial. Locked design documents are handled through the decision proposal.

Rendered inspection showed the existing bright brocade and emissive costume markings overpower the soft cel look. Scope includes profile-driven costume palette, texture detail and glow attenuation in ShinobiNatureRenderer, preserving existing nature data.

## Outcome

Completed 2026-12-03 on `codex/T-121-soft-cel-trial` in the separate `PixelMages-T121` worktree.

- Both normal scene entry points use the dedicated soft cel profile. The Lab selector is in the left panel, and the arena selector is in F2 Visual Settings. Pixel art remains selectable. F1 continues to change resolution independently, and reselecting Soft cel restores native rendering.
- Native viewport dimensions track the display with 4x MSAA and bypass pixel snapping, overscan, downsampling and upscale experiments. Native UI and world input mapping remain aligned.
- Both material shader variants use three broad softened lighting bands with an exact zero-softness legacy path. Profile-driven texture detail, costume pigment overrides and glow attenuation retain authored nature data and chakra effects.
- Added shared simple timber, paper, stone and moss courtyard dressing to the existing scenes. It has no gameplay collision. Original dressing returns with the pixel preset.
- New scripts have generated `.uid` files. Import succeeded. Rendered both scenes using Forward+ on RTX 4060 and inspected the output. Stills are in `art/previews/T-121/`, including attacks and lightning jutsu.
- Full GUT run passed 582/582 tests at the initial implementation checkpoint. Final focused validation passed 3 soft cel tests / 25 assertions, 2 pixel presentation tests / 13 assertions and 5 screentone tests / 21 assertions. Reviewer independently passed Ronin nature tests (2 / 16) and reran the final soft cel tests (3 / 25).
- Agent `review_soft_cel` found one preset identity/reselection issue. Fixed both UIs and added a regression test. Final review has no blocking findings. A deferred screentone attachment/teardown leak found during roundtrip tests was also fixed. Final focused checks have no orphan/error output.
- Decision 52 records the rendering direction proposal. Locked design documents await reconciliation. Human retains merge ownership.

## Limits and follow-up direction

- This is a rendering and palette trial with basic environment dressing. The existing ornate rigged character geometry and animations still differ substantially from the generated concept character. A finished courtyard and replacement character art need their own asset work.
- The existing ghost-trail compositor reports that the depth buffer lacks stencil and disables the trail during GPU captures. This occurs in the captured preset comparison. The GPU run also reports texture RIDs at shutdown. These compositor/render teardown limitations are recorded, and no compositor changes are included.
- During this work the human chose a third-person follow camera with free rotation and a clear view around the shinobi, to support stealth. Camera-relative movement, aiming, obstruction handling and controls require a separate implementation scope. The rendered trial retains the existing camera while that direction is explored.
- The human also requested more art-style concepts. A separate generated comparison shows painterly, ink-print and sculpted options from the chosen third-person viewpoint. These are concept previews, and the next art choice is pending.
