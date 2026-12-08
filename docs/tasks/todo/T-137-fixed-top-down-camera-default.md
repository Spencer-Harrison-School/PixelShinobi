# T-137: Fixed top-down camera as the default again

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-137-fixed-top-down-camera-default`
- **Depends on:** none

## Goal

Make the fixed-angle top-down follow camera the default in the arena and the Shader Lab
(decision 58). The third-person follow camera from T-122 stays in the code as a dormant option.

## May touch

- `game/render/ink_print_visual_style_profile.tres` (it sets `third_person_enabled = true`)
- `game/render/visual_style_profile.gd`, `game/render/third_person_camera.gd`
- `game/render/shader_lab_controller.gd`, `game/rooms/arena_main.tscn`
- `game/actors/player/player_controller.gd` (camera-relative movement and aim only)
- `game/tests/render/**`, `game/tests/**` expectations that assumed the follow camera
- This ticket and `docs/tasks/README.md`

## Done when

- [ ] Both scenes start on the fixed camera with every style preset; no preset turns the follow
      camera on by itself.
- [ ] The left stick moves and aims in fixed world directions; the right stick is read only
      while RT is held.
- [ ] Aim assist, taijutsu lock and throw snap behave as they did before T-122.
- [ ] The follow camera can still be switched on from the Shader Lab for comparison.
- [ ] Tests pass. Checked in the Shader Lab and the arena.

## Notes

- Not in scope: choosing the render style, and the future of the jump (T-130). Both are open
  under decision 58.
