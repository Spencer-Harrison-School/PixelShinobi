# T-109: Powerful running arm swings and impactful run starts/stops

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-109-powerful-run-arm-swing`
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
- `game/tests/actors/test_locomotion.gd`, `test_run_animation.gd`, `test_dash_animation.gd`, `test_player_combat.gd`
- `game/tests/capture_t109_run.gd` and generated `.uid` files
- This ticket, `docs/tasks/README.md`, `docs/decisions.md`

## Done when

- [x] `run` has powerful, readable forward/back arm swings coordinated with opposite-leg steps; the arms no longer stay swept behind the back. Torso/shoulder counter-rotation supports the gait.
- [x] `run_launch` has a brief compressed push-off, a restrained stretch on the initial drive, and a clean handoff into the running cycle. Movement begins immediately; gameplay never waits for anticipation.
- [x] The run stop/skid (`dash_land`, currently shared with dash landing) compresses on the foot plant, briefly overshoots/rebounds, then settles. Stretch/squash is subtle at gameplay zoom, preserves plausible volume and returns to the neutral proportions.
- [x] Deformation affects presentation only: collision, attack reach, movement speed, acceleration, dash distance, invulnerability and input/cancel timing remain unchanged.
- [x] Start/run/stop transitions are continuous, foot contacts remain credible at analog speeds, and rapid direction changes or attack/dash interruptions cannot leave scale/deformation stuck on the character.
- [x] Weaving and giant-shuriken wire steering retain their upper-body layers over moving legs. Carried tools, drawn grips and cloth remain attached correctly; arm swings do not sweep through the coat or tools.
- [x] The shared dash landing and moving dash exit still transition cleanly after changing the run stop clip.
- [x] Export the GLB from source, retain all unrelated clips, and check clips/transitions in the Shader Lab's existing animation review and in the arena at gameplay zoom. Include start/run/stop strips or captures.
- [x] Appropriate animation/transition regressions and full GUT pass; independent review before merge.

## Notes

- Requested by the human on 2026-12-01; implemented by Codex on the same date.
- Read `docs/tech/combat-animation-principles.md` alongside the required design, architecture and rendering docs. Judge impact at the actual pixel-art gameplay scale.
- Existing `run`, `run_launch` and `dash_land` are the starting clips; reuse the existing locomotion state owner and speed-matched playback. Do not add a separate animation scene.
- Decision 47 records the requested change from the locked design's ninja-run description; locked design docs are not edited by this ticket.

- Scope discrepancy: the existing arms-swept-back regression lives in `game/tests/actors/test_locomotion.gd`, absent from May touch. Human approved adding this existing test file to scope on 2026-12-01.

## Outcome and validation (2026-12-01)

- Replaced the quiet trailing arms with a 104-degree upper-arm swing, bent elbows, opposing shoulder/pelvis yaw and delayed elbow/wrist motion. The planted-foot cycle, stride, root path and playback contract remain unchanged.
- The ten-frame launch compresses the pelvis to -0.18 m, opens to -0.075 m on the drive, then lands on the existing run entry phase. Its arms drive against the leading knee rather than trailing together.
- The shared 22-frame stop compresses to -0.30 m, rebounds to -0.22 m and settles to a -0.27 m braced crouch before the existing idle blend. Feet stay pinned through the rebound. Squash/stretch uses the pose (knees/hips/torso), with unit mesh/bone scale and unchanged bone lengths; no scale state can linger after cancellation.
- No gameplay or runtime animation-state code changed: movement/acceleration, attack reach, dash distance/invulnerability, cancel windows, weave/wire layering and cloth/gear attachment owners are preserved.
- Re-exported the full GLB with Blender 5.3. All 38 clips retained. Independent binary accessor comparison found only `run-loop`, `run_launch`, `dash_land` and the dependent `dash` handoff changed; unrelated clips are identical. `--skip-mocap-references` leaves unrelated overlay JSON untouched during animation-only exports.
- Godot 4.7.2 headless import passed; both new GDScript UID files included. Full GUT **498/498 passed**; final focused T-109 tests **5/5, 64 assertions**, after replacing repeated scale assertions with a maximum-error assertion per clip/action. Existing foot-plant/analog playback, dash transitions, immediate movement and combat tests all pass.
- Regressions measure forward/back hand travel, opposite hand/foot coordination, full-body handoffs, load/drive and plant/rebound/settle heights, unit scales, upper-body weave/wire replacement and collision/proportion invariance during interruptions. Updated the obsolete trailing-arm test in `test_locomotion.gd` with human-approved scope expansion; retained its lean/loop/bob checks.
- Forward+/Vulkan captures inspected in Shader Lab review mode and real Shader Lab/arena play at gameplay zoom. `review/t109/review_*.png` scrubs the launch/run/stop; `lab_*` and `arena_*` include real controller-driven start/run/stop with all four carried tools, wire/weave poses, and standing/moving dash exits. Each start/run/stop travels about 5.376 m and finishes in idle. Screenshots crop at logical resolution and enlarge 3x; review strips also check the more distant ortho-18 view, while play uses the shipped ortho-9 profile.
- Reproduce: `godot --path game --windowed --resolution 1280x720 --fixed-fps 60 -s res://tests/capture_t109_run.gd -- --output=<absolute capture directory>`.
- Animation checklist: opposite-step silhouettes and limb separation pass (run review frames 0/21); delayed shoulder/elbow/wrist arcs pass; launch load/drive frames 0/4-5 and stop plant/down/rebound frames 4/8/15 read at gameplay zoom; foot planting, seamless run loop and exact entry poses pass measured regressions; visible carried tools/cloth and layered seals/wire remain attached. Effects-on play and shared dash landing/exit pass the gameplay captures. Strike-specific contact/damage checklist items are not applicable to locomotion.
- Independent agent review `review_t109` completed with **no remaining actionable findings**. Its initial static/occluded capture finding was corrected with real controller input and enemy suppression in the capture helper.
- Existing headless cleanup logs contain null-material messages and WaterPrison freed-object casts, previously documented in T-108. Graphical capture shutdown reports the same seven texture RIDs; no graphical script errors. These unrelated diagnostics were not changed.
- Human approved merging on 2026-12-01; ticket moved to `completed/` with status `done`. Decision 47 remains proposed and locked design docs remain untouched. Original checkout's unrelated changes are preserved in place.

## Merge closeout (2026-12-01)

- Human approved the implementation and explicitly requested merging into main.
- Integrated main's T-110 first; only the task board conflicted. Preserved T-110's row/status and moved T-109 to Completed. No code or generated-asset conflicts.
- Independent implementation review remains valid: integration adds T-110 unchanged and makes only ticket/board closeout edits to T-109.
- Combined T-109/T-110 validation: Godot import passed; full GUT 523/523 tests, 9,803 assertions. Forward+/Vulkan start/run/stop and dash captures passed in both scenes with no graphical script errors. Shader Lab model/review/live play all reference the updated shared GLB and catalog.
