# T-005: Grey-box room, camera, movement, aim + dash

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-005-room-player`
- **Depends on:** none

## Goal

Build a single grey-box combat room with walls and a door that locks while enemies are alive,
a fixed orthographic follow camera, and the player with movement, aim and a dash. Use
`shinobi_mage.glb` as the player visual; it's static until T-018 adds a rig.

## May touch

- `game/rooms/`
- `game/actors/player/` (except `model/`)
- `game/project.godot` (main scene + input map for movement, aim, dash)

## Done when

- [x] `rooms/test_room.tscn` is the main scene and runs.
- [x] Movement uses an exported speed and acceleration. The player exposes
      `heading: Vector3` (movement) and `aim: Vector3`, from the right stick or the mouse.
- [x] Dash (A / Space): exported distance, duration, cooldown and invulnerability window.
- [x] The camera is orthographic, at a fixed pitch of 30–45°, with no rotation. A logical
      `CameraRig` follow node lets T-009's `PixelCameraController` attach as the snapped
      render camera.
- [x] Simulation uses unquantized positions (see `docs/art/rendering-spec.md`).
- [x] The door's lock and unlock are driven by a signal, so T-007's encounter director can
      control them.

## Notes

- 2026-11-27: Started isolated worktree `PixelMages-codex-T005`. Uses input actions
  `move_left/right/up/down`, `aim_left/right/up/down`, and `dash`; T-004 should preserve
  these mappings when adding weave controls. Simulation body and logical camera remain
  unsnapped. The room exposes `set_encounter_locked(bool)` and `encounter_lock_changed`
  for T-007; player exposes `start_dash()`, `is_invulnerable()`, and dash signals.
- Godot 4.7.2 import and 60-frame headless main-scene launch passed. A temporary
  physics probe passed 17 checks covering acceleration, stopping, stick aim, exact dash
  distance, invulnerability, cooldown, wall collision, door signals and camera projection.
  Captured and inspected the scene at 1280x720. A combined graphical test probe had a
  synthetic stick-aim check interrupted by real mouse motion; the deterministic headless
  probe passed. Physical controller playtesting remains part of T-004 acceptance.
- Independent Codex agent review found and verified the fix for joypad bindings defaulting
  to device 0. Movement, aim and dash now match device indices 0, 1 and 3. No remaining
  merge blockers; human explicitly authorized merging into main. Physical controller
  playtesting of this room remains unverified.
- T-009 can replace the camera child without modifying the logical follow position.
