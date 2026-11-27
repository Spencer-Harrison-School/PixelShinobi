# T-005: Grey-box arena + fixed camera + player movement

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-005-arena-player`
- **Depends on:** none

## Goal

Build a flat grey-box arena with walls, a fixed-angle orthographic follow camera (no rotation or zoom), and
a capsule mage with a cone "hat" that moves with the left stick or WASD.

## May touch

- `game/arena/`
- `game/actors/player/`
- `game/project.godot` (main scene + input map for movement)

## Done when

- [ ] `arena/arena.tscn` is the main scene and runs.
- [ ] Movement uses an exported speed and acceleration. Movement direction is exposed as
      `heading: Vector3` (spells use it for aiming).
- [ ] The camera is **orthographic**, at a fixed pitch of 30–45°, with no rotation. Use a
      logical `CameraRig` follow node, so T-009's `PixelCameraController` can attach as the
      snapped render camera later.
- [ ] Movement and simulation use unquantized positions (see `docs/art/rendering-spec.md`).

## Notes

- **Scope change (2026-11-27, design v0.2):** the arena becomes a single **room** (walls, a door that locks while enemies live) under `game/rooms/`. The player also needs right-stick and mouse aim (`aim: Vector3`), a **dash** (A / Space, brief invulnerability, exported distance, duration and cooldown), and `shinobi_mage.glb` as the visual (static is fine until T-018). Keep `CameraRig` for T-009.
