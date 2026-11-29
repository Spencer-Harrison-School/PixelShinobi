# T-077: Design v0.4 reconciliation, ticket cleanup and Shader Lab consolidation

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-077-docs-v04-and-lab-cleanup`
- **Depends on:** T-060 to T-073 (all on `main`)

## Goal

The human, 2026-11-29: update all design documentation with the latest changes and
decisions, clean up the tickets and remove unused scenes. The Shader Lab is the core scene,
next to the base combat scene with enemies (the arena). Anything new extends the Shader Lab.

## May touch

- `docs/` (design docs, decision log, tech docs, rendering spec, tickets and board)
- `README.md`, `AGENTS.md`
- Standalone lab and test scenes in `game/` and their scripts, plus assets only they used
- `game/render/shader_lab_controller.gd` (a capture helper only)
- `art/characters/ronin_shinobi/capture_*.gd`, `art/characters/shinobi/` (references to removed scenes)
- `game/actors/enemies/README.md`, `game/actors/enemies/training_dummy.gd` (move and comment)

## Done when

- [x] Design docs are v0.4 and match `main`: decisions 35–39 folded in, 34 superseded. Decisions
      40 (reconciliation) and 41 (two working scenes) are recorded.
- [x] Architecture, rendering spec, README and AGENTS.md describe the current code and the
      two-scene rule.
- [x] Unused scenes are removed and nothing still references them (code, tests, art tools, docs
      outside completed tickets).
- [x] Tickets are tidied: superseded ones cancelled, open ones annotated, board updated.
- [x] Headless import and the full GUT suite pass.
- [x] Human review and merge.

## Outcome (claude, 2026-11-29)

- **Removed scenes (13) and their scripts:** `debug/weave_lab`, `debug/combat_animation_lab`,
  `debug/cloth_springs/cloth_springs_lab` (and `sign_trail`, `stick_view`, `trigger_bar`),
  `jutsu/lab/jutsu_lab`, `rooms/test_room`, `actors/enemies/enemy_reaction_lab` (and
  `launch_reaction_lab.ps1`), `actors/enemies/grunt_test_room`,
  `actors/player/model/shinobi_preview`, and `render/render_test`, `lighting_test`,
  `environment_test`, `edges_test`, `shinobi_render_test` (and their controllers). Also removed:
  five materials only those scenes used (`arena_floor`, `cloth_poncho`, `cloth_scarf`,
  `emissive_eyes`, `emissive_spell`) and the legacy `art/characters/shinobi/preview_animations.gd`.
- **Kept:** `render/shader_lab.tscn`, `rooms/arena_main.tscn` and the component scenes (player,
  grunt, sparring partner, jutsu shapes, HUD, visual settings, fireflies). `TrainingDummy` moved
  to `actors/enemies/` because `test_jutsu_shapes.gd` uses it.
- **Shader Lab extension:** `ShaderLabController.prepare_model_capture()` gives offline capture
  scripts a clean model stage. `capture_run.gd` and `capture_weave.gd` now load the Shader Lab
  instead of `shinobi_render_test.tscn`. Checked: `capture_run.gd` renders all 8 run beats.
- **Tickets:** T-028 cancelled (superseded by decision 39). Notes added to T-038, T-041, T-063
  and T-065 about where to test now. T-065 is merged but waits on the human's controller check.
- **Found while documenting:** ground effects and T-065's breakables share collision layer 6.
  Recorded in `architecture.md`; give breakables their own layer before breakable props land.
  `JutsuDef.recipe` and `JutsuMatcher` are legacy and unused by the live cast path.
- Godot 4.7.2 headless import is clean; GUT 243/243.
- 2026-11-29: Human approved and asked to merge into `main`. Moved to `completed/`.
