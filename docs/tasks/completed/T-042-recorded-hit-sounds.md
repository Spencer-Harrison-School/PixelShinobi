# T-042: Recorded melee hit sounds

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-042-recorded-hit-sounds`
- **Depends on:** T-038

## Goal

Lightly clean the human's recordings in `sounds/`, soften shrill frequencies and retain bass.
Split kick1 into two hits and kick2 into three. Assign one sample per Wind Step and Gentle
Palm move; temporarily remove Flowing Hands (called Flowing Fist by the human) from selection.

## May touch

- `art/audio/` (reproducible processing script and processing notes)
- `game/audio/hits/` (exported WAVs and import metadata)
- `game/core/data/taijutsu_move.gd`
- `game/data/taijutsu/wind_step.tres`, `game/data/taijutsu/gentle_palm.tres`
- `game/actors/player/player_controller.gd`
- `game/render/impact_feedback.gd`, `game/render/shader_lab_controller.gd`
- `game/tests/render/test_combat_feedback.gd`, `game/tests/render/test_shader_lab.gd`
- `docs/tasks/todo/T-042-recorded-hit-sounds.md`, `docs/tasks/README.md`

## Done when

- [x] Eight trimmed, cleaned single-hit WAVs exported; original recordings preserved.
- [x] Every selectable melee move has one assigned sample, played once at confirmed contact.
- [x] Flowing Hands is temporarily absent from the lab style picker.
- [x] Headless import and GUT pass; processing and assignments documented.

## Notes

- 2026-11-28: Human approved task creation and implementation. No design documents changed.
- Human listening remains available for subjective tone/volume tuning.
- 2026-11-28 (codex): Exported eight 48 kHz mono WAVs, 0.201–0.278 seconds each,
  with light denoising, warm EQ, softened highs, short fades and -2 dBFS peaks.
  Signal checks: one dominant transient in each export, no clipping, zero endpoints;
  energy above 4 kHz is 0.004–0.252%, final 10 ms RMS is -60 to -103 dBFS.
- Added `TaijutsuMove.hit_sound`; assigned four kicks to Wind Step, the three hit recordings
  to Gentle Palm lights and the fifth kick to its charged palm. Original pitch is retained.
  Replaced the synthesized click, suppressing duplicate audio from extra targets in a swing.
  Misses stay silent. Audio is independent of the visual burst budget.
- Removed Flowing Hands from the current shader lab selector; kept its data and animation
  library. The older standalone `game/debug/combat_animation_lab.gd` is outside this task's
  file list and still has its legacy selector; no edits made there.
- Godot 4.7.2 headless import passed. Full GUT suite: **173/173**, 4835 assertions.
  `git diff --check` passed. Processing recipe and mapping: `art/audio/README.md`.
- Initial implementation held for independent review and human merge authorization.
- 2026-11-28: Human explicitly requested merge and integration into the shader lab / normal
  game, authorizing the agent to perform the merge. Normal arena already uses the same player
  controller and assigned Wind Step resources, with its 3D audio listener enabled. Found and
  fixed the shader lab's disabled SubViewport audio listener in its existing controller;
  added a regression assertion. Independent reviewer is checking the change before merge.
- Independent review (`review_t042`) approved after the listener fix; no remaining actionable
  findings. Reimport passed, full GUT **173/173** (4836 assertions), both normal arena and
  shader lab passed 60-frame headless startup checks. Human authorized local merge.
