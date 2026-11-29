# T-040: Animation review mode in the shader lab

- **Owner:** claude
- **Status:** done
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

- [x] A Review mode in the lab: choose a clip, play and pause, step one frame at a time,
      scrub, and set playback speed (including slow motion).
- [x] Onion skins: faint ghosts of earlier and later frames, which can be toggled.
- [x] A note box: type a note on the current frame and save it. Notes go to
      `docs/animation_notes/<clip>.md` with the clip, frame, time and text, and read back
      when the clip is selected.
- [ ] It works at game zoom and in close-up.
- [x] Headless import and the full GUT suite pass, with tests for the note file round-trip.

## Notes

- 2026-11-28 (claude): Built as its own component so the lab controller stays the same size.
  - `render/shader_lab_review.gd` (`ShaderLabReview`): clip picker (every clip in the GLB),
    play/pause, ±1 frame, frame scrubber, speeds 0.1/0.25/0.5/1×, onion-skin ghosts (blue for
    earlier, orange for later, one each side 6 frames apart by default; `onion_count` and
    `onion_step_frames` are exports), and pinned notes. Clicking a note jumps to its frame.
    Keys: Space, ←/→, O.
  - `render/animation_note_book.gd` (`AnimationNoteBook`): one Markdown table per clip in
    `docs/animation_notes/<clip>.md` (frame, time, note); hand edits are fine.
  - Lab: an "ANIMATION REVIEW (F2)" toggle at the top of the left panel. Review replaces the
    right-hand shader panel and hides the slash, smear and dust effects. Picking another model
    mode leaves review. Zoom (mouse wheel) and orbit (Q/E or drag) still work.
  - Tests: `tests/render/test_shader_lab_review.gd` (note round-trip; stepping, held playback,
    ghosts, onion toggle, pinned note, leaving review). Full suite 169/169.
  - Open: human check at game zoom (F1 resolution) and close-up.
- 2026-11-29: Human approved closeout. Gameplay zoom and close-up verification were not separately recorded.
