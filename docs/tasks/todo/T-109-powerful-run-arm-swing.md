# T-109: Powerful running arm swings and impactful run starts/stops

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-109-powerful-run-arm-swing`
- **Depends on:** T-108

## Goal

Replace the Ronin's arms-behind-the-back anime run with a powerful running gait: strong arm swings timed against the steps. Add a small amount of stretch and squash to the run's start and stop so push-off and planting feel weighty and immediate.

## May touch

- `art/characters/ronin_shinobi/locomotion.py`, `dash.py`, `rig.py`, `export_game_glb.py` (animation authoring and export support only)
- `art/characters/ronin_shinobi/review/` (animation review captures)
- `game/actors/player/model/shinobi_mage.glb` (generated export)
- `game/actors/player/player_animator.gd`, `player_controller.gd` (presentation and transition hooks only)
- `game/core/data/animation_catalog.gd` (only if clip registration changes)
- `game/render/shader_lab_review.gd`, `shader_lab_controller.gd` (review/capture tooling only)
- `game/tests/actors/test_run_animation.gd`, `test_dash_animation.gd`, `test_player_combat.gd`
- `game/tests/capture_t109_run.gd` and generated `.uid` files
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`

## Done when

- [ ] `run` has powerful, readable forward/back arm swings coordinated with opposite-leg steps; the arms no longer stay swept behind the back. Torso/shoulder counter-rotation supports the gait.
- [ ] `run_launch` has a brief compressed push-off, a restrained stretch on the initial drive, and a clean handoff into the running cycle. Movement begins immediately; gameplay never waits for anticipation.
- [ ] The run stop/skid (`dash_land`, currently shared with dash landing) compresses on the foot plant, briefly overshoots/rebounds, then settles. Stretch/squash is subtle at gameplay zoom, preserves plausible volume and returns to the neutral proportions.
- [ ] Deformation affects presentation only: collision, attack reach, movement speed, acceleration, dash distance, invulnerability and input/cancel timing remain unchanged.
- [ ] Start/run/stop transitions are continuous, foot contacts remain credible at analog speeds, and rapid direction changes or attack/dash interruptions cannot leave scale/deformation stuck on the character.
- [ ] Weaving and giant-shuriken wire steering retain their upper-body layers over moving legs. Carried tools, drawn grips and cloth remain attached correctly; arm swings do not sweep through the coat or tools.
- [ ] The shared dash landing and moving dash exit still transition cleanly after changing the run stop clip.
- [ ] Export the GLB from source, retain all unrelated clips, and check clips/transitions in the Shader Lab's existing animation review and in the arena at gameplay zoom. Include start/run/stop strips or captures.
- [ ] Appropriate animation/transition regressions and full GUT pass; independent review before merge.

## Notes

- Requested by the human on 2026-12-01. This is a future implementation ticket; only the ticket is being created now.
- Read `docs/tech/combat-animation-principles.md` alongside the required design, architecture and rendering docs. Judge impact at the actual pixel-art gameplay scale.
- Existing `run`, `run_launch` and `dash_land` are the starting clips; reuse the existing locomotion state owner and speed-matched playback. Do not add a separate animation scene.
- Decision 47 records the requested change from the locked design's ninja-run description; locked design docs are not edited by this ticket.
