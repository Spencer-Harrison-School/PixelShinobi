# T-036: Fluid combat in the live shader lab

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-036-shader-lab-combat`
- **Depends on:** T-027 live lab, T-032–T-035

## Goal

Wire both martial arts libraries, shared free chaining, rigged exchanges and timed infusion into the existing live shader lab. Preserve hot reload, uniform inspection, legacy presets, orbit, slow playback and scrubbing. Requested by the human on 2026-11-28.

## May touch

- `game/render/shader_lab_controller.gd`, `game/render/shader_lab.tscn`
- `game/render/shader_lab_combat_preview.gd` (new local-clock adapter)
- `game/tests/render/test_shader_lab.gd`
- `tools/launch_shader_lab.ps1`
- `art/renders/t036/` (evidence and review notes)
- This ticket, `docs/tasks/README.md`, generated `.uid` sidecars within scope.

## Done when

- [x] Both styles, all 24 new moves and legacy clips are selectable.
- [x] Shared-runtime chains, range, target exchanges and prepare/cast infusion work.
- [x] Pause/speed/scrub, shader targets, natures and reload cooperate.
- [x] Import, GUT checks and Forward+ pixel-resolution captures pass.
- [x] Independent review completed; review for human merge.

## Notes

- 2026-11-28: Isolated branch stacks on T-035. No locked design changes.

- 2026-11-28: Human additionally requested normal movement and attacking in the shader labs. Add live player controls, floor/wall collision, target placement, and camera-input conflict handling. Live mode uses Space for dodge, E for prepared cast, Alt+left drag for orbit, P for playback pause. Existing animation-only presets retain their original controls.

## Review-driven scope additions (before edits)

- `game/render/shader_lab_camera.gd`: debug-only camera yaw; keep gameplay actors under an unrotated world parent.
- `game/render/shader_lab_input.gd`: root-viewport input bridge, forwarding unhandled events into the world SubViewport after native UI processing.
- `game/actors/player/player_controller.gd`: optional control_yaw (default zero) for camera-relative movement/stick aim in the orbitable debug lab. Existing arena controls remain zero-yaw.
- Independent review found weave lock restoration, timeline source/gameplay mapping, twin-weave global time leakage and spawned-jutsu cleanup gaps. Fix and add regressions in this ticket.

- 2026-11-28: Implemented default live player controls, two twelve-move style libraries, individual/mixed previews, rigged target AI, explicit infusion preparation/casting, source-aligned scrubbing, local pause/slow clock, camera-only orbit with camera-relative controls, root-to-SubViewport input bridge, shader/GLB reload for live actors and reset cleanup. Independent agent reran 145/145 tests and found no remaining blockers. Forward+ captures at 640x360 and 320x180 are in `art/renders/t036/`.
- Human explicitly requested merging this integration and the stacked T-032–T-035 changes to main on 2026-11-28; this supersedes the usual human-only merge workflow for this delivery. Earlier art/controller acceptance checkboxes are not treated as implicitly approved.

- Handoff scope: update T-032–T-035 ticket merge notes/acceptance checkboxes with the explicit merge authorization, without marking pending human visual acceptance complete.

- Merged to main as `3c82be8` on 2026-11-28 after explicit human authorization. Import and all 145 GUT tests pass in the main worktree. Shader lab launched from `C:/Users/Spenc/Projects/PixelMages-integration-main`.
