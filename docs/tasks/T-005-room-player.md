# T-005: Grey-box room, camera, movement, aim + dash

- **Owner:** codex
- **Status:** todo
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

- [ ] `rooms/test_room.tscn` is the main scene and runs.
- [ ] Movement uses an exported speed and acceleration. The player exposes
      `heading: Vector3` (movement) and `aim: Vector3`, from the right stick or the mouse.
- [ ] Dash (A / Space): exported distance, duration, cooldown and invulnerability window.
- [ ] The camera is orthographic, at a fixed pitch of 30–45°, with no rotation. A logical
      `CameraRig` follow node lets T-009's `PixelCameraController` attach as the snapped
      render camera.
- [ ] Simulation uses unquantized positions (see `docs/art/rendering-spec.md`).
- [ ] The door's lock and unlock are driven by a signal, so T-007's encounter director can
      control them.

## Notes
