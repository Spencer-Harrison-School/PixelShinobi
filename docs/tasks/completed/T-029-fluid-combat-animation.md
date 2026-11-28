# T-029: Fluid character animation, reactive cloth and impactful combat

- **Owner:** codex
- **Status:** done
- **Branch:** `codex/T-029-fluid-combat-animation`
- **Depends on:** T-018, T-019, T-017, T-026, T-027, T-028

## Goal

Replace the Shinobi Mage's placeholder presentation with polished animation on the actual
model: fluid movement and independent aiming, convincing punches and kicks, reactive cloth,
responsive transitions, and contact-driven enemy/impact feedback. Quality is judged during
real controller combat at the shipped camera and pixel resolutions, not only in a preview.

## Starting point and constraints

T-018 supplies an in-place 29-bone rig with scarf chains, poncho controls, and 15 placeholder
clips. Its cloth motion is authored follow-through; there is no cloth simulation or finger
rig. T-017 currently plays those clips and uses gameplay-owned movement/hit windows.
Use `game/actors/player/model/shinobi_mage.glb` and reproducible sources in `art/characters/shinobi/`.
Preserve the chosen silhouette, all nature material-slot names, feet origin, and nature
palette bindings. Rig/weights may be improved, including hands if needed for readable signs.

Read the locked rendering spec and use the current 45-degree orthographic arena camera.
Do not change camera, render resolution, damage rules or enemy attack telegraphs to conceal
animation problems. Source art stays under `art/`; only runtime exports enter `game/`.

## Work packages

### 1. Establish a measurable baseline

Capture the current actual-model locomotion, aiming, complete Wind Step tree, weave/cast,
hit/death and cloth behavior. Record visible defects and baseline frame times on the same
machine/renderer used for final comparison. Build a reusable combat-animation lab with
direction/velocity/aim overlays, move phase and hitbox overlays, slow playback, animation
selection and repeatable target scenarios; final acceptance also requires live arena play.

### 2. Locomotion, aiming and transitions

- Replace abrupt clip switching with appropriate AnimationTree blending/layers or a clearly
  documented equivalent. Blend idle/start/run/stop, strafing/backpedaling and turns so feet,
  hips, torso and arms communicate movement versus aim without sliding or corkscrew twists.
- Support stationary 360-degree aiming, moving in one direction while aiming in another,
  reversals, diagonal movement and rapid stick changes. Bound torso twist and use turn/step
  transitions when aim exceeds that range; avoid instant 180-degree pose flips.
- Preserve responsiveness: animation blending must not delay dash, cast, buffered attacks,
  hit reactions or legal cancels. Match stride/playback to actual displacement and use foot
  planting or equivalent correction where it improves visible contact.
- Define turning authority by state. During a strike, animation, lunge, hitbox and impact
  agree on facing; permit deliberate redirection at documented points between strikes.
  Avoid unrestricted mid-contact tracking or silent auto-targeting changes.
- Integrate T-028 gesture/sign-complete/prepared/cast hooks. Movement can continue beneath
  sign poses where allowed; prepared idle is visually distinct and aiming resumes smoothly.
  Add recognizable hand/arm poses for the pilot signs and an actual cast release pose.

### 3. Attacks and responsive combat

- Re-author the full Wind Step set on the real model: three-light string/finisher, launcher,
  guard break, charged heavy, dash strike; also polish dash, hit and death transitions.
  Punches need planted support, hip/shoulder rotation, extension, readable contact and
  recoil/follow-through. Kicks and finishers need equally credible weight and balance.
- Author distinct anticipation/contact/recovery poses and transitions between combo branches.
  Use brief anticipation that communicates power without making routine inputs sluggish.
- Drive animation timing and gameplay move windows from one documented timing contract.
  At representative speeds, damaging frames must coincide with the striking limb's reach;
  hitboxes cannot lead the fist or linger after recovery. Preserve gameplay-authoritative
  collision/movement; introduce root motion only if explicitly reconciled with it.
- Keep input buffering and legal dash cancels responsive through blends, charged attacks,
  hits, weave transitions and casts. Document input-to-visible-response measurements at
  60 fps; target response on the next simulation tick when the state permits an action.
- Distinguish a clean whiff from confirmed impact. Enemies react to contact direction and
  strength, with stronger reactions for existing stagger/knockback/finisher events. Visual
  flinches must not secretly interrupt attacks or change existing stagger/immunity rules.

### 4. Reactive cloth on the actual model

- Improve scarf/poncho topology, weighting and control bones as necessary. Implement stable
  secondary motion (bone springs, baked motion plus procedural response, or another measured
  approach) reacting to acceleration, braking, turning, dash, punches, knockback and landing.
- Cloth should lag, catch up, overshoot and settle rather than repeat a generic waving loop.
  Keep roots attached and preserve readable silhouette, hands and striking limbs.
- Include practical body collision/angle constraints to prevent persistent torso/leg
  penetration, scarf inversion or stretching. Test maximum-speed turns and interrupted moves.
- Handle teleport/respawn/reset, pause/resume, frame-rate changes and any time dilation
  without explosive motion, jitter or NaNs. Reset simulation state when appropriate.
- Export damping/stiffness/limits and quality controls through appropriate Resources.
  Full mesh cloth simulation is not mandatory; convincing, stable visible results are.

### 5. Contact shader, effects and feedback

- Add a dedicated impact shader/material and contact effect at the actual hit point, oriented
  by contact direction. Readable pixel-scale bursts/rings/streaks should communicate punch
  impact and stronger finishers without covering the animation or enemy telegraph.
- Add a short affected-material hit response that preserves nature colors and the existing
  lighting/edge pipeline. Restore materials after interruption, pooling, death and respawn;
  do not mutate shared Resources for all enemies.
- Trigger shader effects, directional reactions, authored/licensed procedural or existing
  audio, optional controller rumble and restrained camera impulse from confirmed hit events.
  Whiffs must not play full impact feedback. Multiple overlapping hits must not multiply
  shake, sound or hit response uncontrollably.
- Evaluate short hit-stop for strong contacts; make duration/strength tunable and disableable.
  Preserve input buffering and do not strand Engine.time_scale or conflict with twin-weave
  slow motion, UI, cloth or pause. Prefer isolated presentation clocks where sufficient.
- Keep continuous animation smooth; pixel-art appearance alone is not a reason to reduce
  animation sampling rate. Effects use the existing internal pixel grid and Forward+ path.

## May touch

- `art/characters/shinobi/` (model/rig/weights, reproducible animation sources, manifests, docs)
- `art/renders/t029/`, `art/audio/t029/` (new review evidence and source assets)
- `game/actors/player/` including `model/` and runtime export/import settings
- `game/actors/enemies/` (reaction animation/presentation only)
- `game/core/combat/taijutsu_router.gd`, `game/core/combat/melee_hitbox.gd`,
  `game/core/combat/hit.gd` (timing/event/feedback integration; preserve damage semantics)
- `game/core/data/taijutsu_move.gd`, `game/data/taijutsu/` (animation/timing/feedback tuning)
- `game/render/combat_feedback_profile.gd`, `game/render/default_combat_feedback_profile.tres`
  (new tunable Resource and default)
- `game/render/impact_feedback.gd`, `game/render/impact_burst.gdshader`,
  `game/render/hit_response.gdshader`, `game/render/materials/t029/` (new)
- `game/render/stylized_material.gd`, `game/render/lighting_ramp.gdshader`,
  `game/render/lighting_ramp_double_sided.gdshader` (opt-in per-instance hit response only)
- `game/audio/combat/` (new exported runtime audio)
- `game/debug/combat_animation_lab.gd`, `game/debug/combat_animation_lab.tscn` (new)
- `game/tests/actors/`, `game/tests/core/test_taijutsu_router.gd`,
  `game/tests/render/test_combat_feedback.gd` (new)
- `.uid` sidecars for added/moved scripts and resources within this scope
- `docs/tasks/T-029-fluid-combat-animation.md`, `docs/tasks/README.md`, `docs/decisions.md`

If the chosen approach needs another file, note the scope issue here before editing it.
No new addons/autoloads without the approvals required by AGENTS.md.

## Done when

- [ ] Actual model has polished locomotion, independent aiming, full Wind Step attack set,
      weaving/sign poses, prepared/cast, dash, hit and death animations with reproducible exports.
- [ ] Controller scenarios pass: start/stop/reverse, aim through 360 degrees, circle-strafe,
      aim opposite movement, all combo branches, charge/release, dash cancel, whiff, hit,
      interrupted attack, prepare while moving, re-aim and cast, death and repeated respawn.
      No visible transition pops, sustained foot skating or excessive torso twist remain.
- [ ] Frame-stepped contact checks show limb reach, lunge, hitbox and effects agree; each
      attack reads differently and produces immediate, appropriately scaled hit feedback.
- [ ] Cloth visibly reacts and settles during the same scenarios without persistent clipping,
      detachment, inversion or instability; check at 30/60/120 fps plus pause/time-scale changes.
- [ ] Impact shader and enemy response trigger only on confirmed hits, preserve material
      isolation, and clean up reliably. Rumble/shake/hit-stop have tunable off switches.
- [ ] Godot import and relevant GUT checks pass. Tests cover timing/cancel regression,
      once-per-contact feedback, material isolation, reset/cleanup and time-scale restoration.
      All new .uid files are included; runtime build does not need Blender.
- [ ] Compare before/after recordings in the arena at 45 degrees, 640x360 and 320x180,
      including close-up actual-model views and a multi-enemy encounter. Record controller
      input-to-response observations and human acceptance of punch impact and cloth quality.
- [ ] Profile the same repeatable encounter before/after on the same documented hardware.
      Target a steady 60 fps (16.7 ms frame budget) at the standard presentation; report median
      and p95 CPU/GPU frame times and animation/cloth/feedback cost. If the baseline already
      exceeds budget, identify that separately and demonstrate the added system's measured
      cost and usable quality settings rather than claiming an unmeasured performance pass.
- [ ] Independent agent review completed; status moved to review for human merge. Human
      visual/controller acceptance is required; passing clip-existence tests alone is insufficient.

## Notes

- 2026-11-28: Live generated-motion review is available in the separate T-029
  worktree via `art/characters/shinobi/motion_generation/launch_preview.ps1`.
  Godot import and desktop playback passed; front kick and side step are shown
  on a reference mannequin in the shader-lab stage. Mage retargeting is pending.

- 2026-11-27: Human requested a high-quality smooth experience with the actual model,
  fluid movement/aiming/cloth, impactful punches, an impact shader and reactive attacks.
  Implementation has not started. Build against T-028's finalized controls and animation
  events to avoid polishing the obsolete cast-on-release behavior.

- 2026-11-27: Kimodo setup is implemented in the separate worktree C:/Users/Spenc/Projects/PixelMages-codex-T029 on codex/T-029-fluid-combat-animation. Scripts/docs are under art/characters/shinobi/motion_generation/ there; external tools/models/outputs are under C:/Users/Spenc/Tools/animation/. Two capture-root-guided trials passed technical export checks. Full-body C3D fitting, shinobi retargeting and all broader T-029 acceptance remain pending. Original poses/ assets and game code were not changed by this setup.


## Approved fluid-combat integration (2026-11-28)

The human approved replacing fixed trees, finishers, launcher/guard-break branches, charging and rhythm rewards with freely chained attacks. T-032 owns routing/data migration; T-033 owns expanded libraries/lab; T-034 owns rigged enemy contact presentation; T-035 owns woven infusion. Existing T-029 locomotion/cloth/generated-motion work stays intact in its original worktree. Integrate those branches rather than overwriting them. Final controller mapping remains T-028-owned.
- 2026-11-28: Human requested live shader-lab viewing. Added the reference preview
- 2026-11-27: Human authorized Kimodo setup following feasibility investigation. Pilot setup is isolated in this worktree; reproducible tooling/docs stay in art/characters/shinobi/motion_generation/. External Python environment, upstream checkout, model cache and generated trials stay under C:/Users/Spenc/Tools/animation/ (outside git). No runtime integration or full T-029 acceptance claimed by this setup.
- 2026-11-27: Kimodo setup subtask completed in `C:/Users/Spenc/Projects/PixelMages-codex-T029` on the task branch. Added reproducible setup, pinned Windows dependency snapshot, CUDA/postprocess diagnostic, explicit verified LLM2Vec adapter loader, generation/export/validation scripts and usage docs under `art/characters/shinobi/motion_generation/`. Environment/model cache/outputs are external under `C:/Users/Spenc/Tools/animation/`.
- 2026-11-27: Read all 142 human-supplied C3D captures from original-workspace `poses/` without errors. Added marker-reference and waist-derived root-path intake; front kick and side step supplied trial paths. Stand-to-run waist-marker gaps are explicitly rejected. Full-body marker fitting and shinobi retargeting remain pending; root-only constraints do not preserve source limb poses.
- 2026-11-27: RTX 4060 CUDA inference, native MotionCorrection, NPZ/BVH export, finite/orthogonal rotation checks, 30 Hz/frame counts and dependency compatibility passed. Two 36-frame/100-step trials passed with both 448-tensor text adapters verified. Front-kick root path mean/max error was 4.94/11.22 cm. No visual, combat-timing, full T-029 or production-quality acceptance claimed; game runtime and shipped GLB untouched.

- 2026-11-28: Closed during board cleanup at the human's request. Superseded by T-038, not completed: unchecked items below remain open there.
