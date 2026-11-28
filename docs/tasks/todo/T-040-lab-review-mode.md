# T-040: Animation review mode in the shader lab

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-040-lab-review-mode`
- **Depends on:** T-038

## Goal

Give the human precise control over animation feedback without Blender. In the live shader
lab they can pick any clip and scrub it frame by frame, slow it down, see onion skins, and
leave notes pinned to a frame. The notes are saved to a file the agent reads as exact
instructions. Agreed with the human on 2026-11-28.

## May touch

- `game/render/` (shader lab scene, controller and a new review panel)
- `game/debug/` (helpers, if needed)
- `game/tests/render/`
- `docs/animation_notes/` (the saved review notes, a new folder)
- `docs/tasks/todo/T-040-lab-review-mode.md`, `docs/tasks/README.md`

## Done when

- [ ] A Review mode in the lab: choose a clip, play and pause, step one frame at a time,
      scrub, and set playback speed (including slow motion).
- [ ] Onion skins: faint ghosts of earlier and later frames, which can be toggled.
- [ ] A note box: type a note on the current frame and save it. Notes go to
      `docs/animation_notes/<clip>.md` with the clip, frame, time and text, and read back
      when the clip is selected.
- [ ] It works at game zoom and in close-up.
- [ ] Headless import and the full GUT suite pass, with tests for the note file round-trip.

## Notes
