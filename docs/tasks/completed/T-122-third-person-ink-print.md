# T-122: Third-person ink-print trial

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-122-third-person-ink-print`
- **Depends on:** T-121 (branch base, awaiting human merge)

## Goal

Implement the human-selected freely rotating third-person follow camera and ink-print rendering direction. Make camera-relative movement, combat, weaving and UI usable through both existing scene entry points.

## May touch

- `docs/tasks/README.md`, this ticket in todo/in-progress/completed, `docs/decisions.md`
- `game/render/third_person_camera.gd` and `.uid`
- `game/render/shader_lab_camera.gd`, `game/render/shader_lab_controller.gd`, `game/render/shader_lab.tscn`
- `game/render/visual_style_profile.gd`, `game/render/ink_print_visual_style_profile.tres`
- `game/render/pixel_render_controller.gd`, `game/render/stylized_material.gd`
- `game/render/lighting_ramp.gdshader`, `game/render/lighting_ramp_double_sided.gdshader`
- `game/render/shaders/ink_print_post.gdshader` and `.uid`
- `game/render/soft_cel_courtyard.gd`
- `game/render/environment_lighting_controller.gd`
- `game/render/ink_print_capture.gd` and `.uid`
- `game/rooms/arena_main.gd`, `game/rooms/arena_main.tscn`
- `game/actors/player/player_controller.gd`, `game/actors/enemies/sparring_partner.gd`
- `game/ui/visual_settings_panel.gd`
- `game/tests/render/test_third_person_ink_print.gd` and `.uid`
- `art/previews/T-122/` (runtime captures)

## Done when

- [x] Arena and Lab offer perspective third-person follow with free mouse/controller orbit.
- [x] Movement follows the camera's horizontal axes. Aiming, dash and committed attacks remain consistent.
- [x] Camera avoids world geometry and handles menus, mouse release and weaving/right-stick conflicts.
- [x] Ink-print look uses restrained paper/ink, readable colour groups and clear chakra at native resolution.
- [x] Both scenes offer ink-print / soft-cel / pixel comparison and support their normal controls.
- [x] Import, focused regression tests and actual GPU captures validate both scenes.
- [x] Another agent reviews and findings are resolved. Record limitations. Human owns merge.

## Notes

Human approved implementation after selecting ink-print or painterly, accepting the ink-print choice, and choosing a freely rotating third-person follow camera. Use mouse movement for orbit while captured, Escape to release, a click in the world to recapture, right stick for orbit outside RT weaving. Existing authored controls and assets are retained as a basis for the trial. Locked design changes go through the decision log.

GPU inspection showed rigged enemies restoring a cached pre-profile costume palette every frame. Scope includes refreshing SparringPartner palette caches when applying the shared rendering profile, preserving telegraph and hit-flash presentation.

## Outcome

Completed 2026-12-03 on `codex/T-122-third-person-ink-print`, based on the T-121 branch. Human owns merge of the stacked branch.

- Arena starts with the ink-print profile and perspective follow camera. Shader Lab preserves its normal Fluid Combat startup and panels, with the same perspective camera. H / controller Back hides the Lab panels for camera control. Game View remains available.
- Click the world to capture the cursor. Mouse movement or right stick orbits. Escape releases the cursor. Opening arena settings or showing Lab panels releases capture. Controller orbit remains available when the cursor is released. RT / Shift reserves right-stick signs, LT / Ctrl retains wire precedence.
- WASD / left-stick movement and move-start aiming sample the same camera yaw. Existing facing and attack commitment remain intact. The third-person view uses a 5 m arm, 60 degree FOV and sphere-swept world obstruction with immediate retraction and eased extension. These are editable camera properties.
- Native ink-print treatment combines muted costume pigments, restrained emissive costume detail, geometry outlines, a subtle paper pass and derivative-filtered surface-anchored hatch strokes in shadow. Bright chromatic chakra bypasses the paper tint. Both shader variants support the ink treatment. Ink print / Soft cel / Pixel art are selectable independently of camera mode.
- Shared courtyard dressing now includes pitched eaves, paper-screen grids, a vermilion gateway and simple maple canopies. Paper facades carry world collision, including camera obstruction. Dressing and its collisions toggle together with the selected presentation.
- Rigged enemy materials refresh their cached base palette when the environment applies the shared style. Telegraph and flash restoration keep working after preset changes.
- Decision 54 records this trial and its control changes. Locked design documents await reconciliation.

## Validation

- Godot import completed with no parse or import errors. New script/shader `.uid` files are included.
- Final complete GUT run passed **588/588 tests**, **10,351 assertions**, 67 scripts. Existing suite reports five warnings and one deprecation. No failed tests.
- New focused regression suite passed **5/5 tests, 27 assertions**, covering native/legacy shader switching, preserved perspective, movement/aim yaw, camera pitch limits and legacy fallback, world collision, display-space mouse orbit, suppressed recapture attacks and enemy palette cache restoration.
- GPU validation used the actual Shader Lab and arena with Forward+ on RTX 4060 at 1440x810. Both successfully cast lightning. Real SubViewport input dispatch checks passed for orbit sensitivity under low-resolution rendering, recapture suppression and cursor release through each scene's menu.
- Inspected runtime frames in `art/previews/T-122/`, including default, orbit, attack, jutsu and soft-cel comparison for each scene.
- Agent `review_ink_camera` reviewed the diff. Fixed two input findings (resolution-dependent mouse sensitivity and recapture clicks starting attacks), added regression coverage, and preserved the Lab startup contract after the initial full test run exposed three failures. Final reviewer reran the focused tests and reported no blocking findings.

## Limits

This is a playable camera/rendering trial with the existing ornate character rigs, animations and simplified courtyard geometry. It differs substantially from the generated concept art and does not provide finished replacement character/environment assets. Character and enemy shapes currently share the existing Ronin-based model.

The existing ghost-trail compositor reports a missing stencil buffer and disables its trail during GPU captures. Offline capture teardown also reports ObjectDB/resource cleanup warnings after exercising jutsu and opening menus. The final headless test suite passes without orphan failures. Capture logs are outside the repository in `C:/Users/Spenc/Projects/PixelMages-T122-captures-final.log` and the test log is `C:/Users/Spenc/Projects/PixelMages-T122-tests-final.log`.
