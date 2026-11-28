# T-027: Arena camera angle and respawn key

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-027-camera-respawn`
- **Depends on:** T-026

## Goal

Raise the starting arena camera pitch from 35 to 45 degrees and add R to respawn by restarting the arena.

## May touch

- `game/rooms/arena_main.gd`
- `game/ui/combat_hud.gd`
- `docs/tasks/todo/T-027-camera-respawn.md`
- `docs/tasks/README.md`

## Done when

- [x] Arena uses a 45-degree orthographic camera with existing snapping and framing.
- [x] R restarts the arena, restoring the player and encounter; F5 still works.
- [x] HUD shows the respawn key.
- [x] Godot import and runtime verification pass; another agent reviews before merge.

## Notes

- 2026-11-27: Human authorized task creation and implementation. Starting from the completed T-026 branch to preserve the latest arena. Respawn intentionally resets the whole encounter, matching the existing F5 restart behavior.
- 2026-11-27: Set arena profile pitch to 45 degrees. Added native HUD R/F5 handling and respawn signal because ArenaWorld's render-only SubViewport does not receive window key events. Expanded the controls legend with the respawn shortcut.
- 2026-11-27: Godot 4.7.2 import and all 100 GUT tests (441 assertions) passed. Temporary Forward+ runtime probe confirmed actual R input replaces the scene after lethal damage, restores full health, and renders a -45-degree camera. Inspected screenshot for camera framing and controls legend. Probe shutdown reports 7 texture RIDs leaked; no script errors remain. Updated game relaunched for playtesting.
- 2026-11-27: Independent agent reviewed final diff and approved with no actionable findings. Ready for human review/merge; changes remain uncommitted on the task branch.

- 2026-11-28: Closed during board cleanup at the human's request. Committed to main with the human's approval.
