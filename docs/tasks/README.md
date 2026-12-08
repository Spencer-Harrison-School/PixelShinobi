# Task Board

One file per task: `T-###-slug.md`. Copy [`_TEMPLATE.md`](_TEMPLATE.md) into [`todo/`](todo/)
to make a new one, using the next unused number (next: **T-143**). Agents update the status in
both their task file and this board.

| Column | Folder | Statuses |
|---|---|---|
| To Do | [`todo/`](todo/) | `todo` |
| In Progress | [`in-progress/`](in-progress/) | `in-progress`, `review` |
| Cancelled | [`cancelled/`](cancelled/) | `cancelled` |
| Completed | [`completed/`](completed/) | `done` |

Move the file and its board row when its status changes folders. Review stays in In Progress.

Design: `docs/design/` **v0.5** (through decision #43 in `docs/decisions.md`; later proposals to #55). The v0.5 controls,
ninja tools, enhancements, nature jutsu and cohesion passes are implemented on `main`, through T-120, including T-120 throw snap and front-weighted taijutsu lock (giant shuriken dropped from play), T-115 combat vocals, T-114 snappy run and new defaults, T-111 enhancement nature models, T-112 manga screentone and T-113 Water Prison banded water.

Rule: **one ticket per ability.** Shared systems can be one scaffolding ticket, but every
enhancement, jutsu or tool move that needs its own animation, sound and tuning gets its own
ticket.

Verify every ticket in the Shader Lab and the arena; new tooling extends the Shader Lab
(decision 41).

## Parallel lanes (round 1, from 2026-11-30)

Three agents work at once, each in its own worktree, each lane in the order listed. A lane takes
its next ticket only when that ticket's dependencies are merged.

| Lane | Owner | Order | Why this lane |
|---|---|---|---|
| Tool gameplay, enemies | codex | T-082 → T-083 → T-063 | T-082/T-083 unblock all tool animation; codex built the v0.5 controls (T-080) they plug into |
| Enhancements, Water Prison | gemini | T-088 → T-089 → T-090 → T-092 | Gemini built the enhancement and jutsu scaffolding (T-085, T-086) |
| Rig and animation | claude | T-095 → T-091 → T-093 → T-096 to T-104 | Claude owns the Ronin rig and the tool models; tool clips land as T-082/T-083 merge |

Shared-file rules, so the lanes don't collide:
- **`game/actors/player/model/shinobi_mage.glb` is generated.** Never hand-merge it. On a
  conflict, merge the source scripts in `art/characters/ronin_shinobi/`, take `main`'s GLB, and
  re-run `export_game_glb.py`. Claude (T-095, T-091, T-093, T-096+) and gemini (T-092) both
  re-export it: merge one export at a time.
- **`player_controller.gd` and `player_animator.gd`** are touched by every lane (T-082, T-083,
  T-090, T-091 to T-093, T-096+). Keep changes additive, rebase on `main` right before review.
  T-090 goes last in gemini's enhancements so T-082 has landed first.
- **`game/core/combat/`:** put each feature in its own new file; edits to shared files
  (`hit_resolution.gd`, `enhancement_stacks.gd`) stay small and additive.

## To Do

| ID | Task | Owner | Depends on |
|---|---|---|---|
| T-118 | [Review locomotion, weaving, reactions and enemy motion](todo/T-118-base-and-enemy-animation-review.md) | codex | T-117 |
| T-119 | [Review taijutsu and ninja tool animations](todo/T-119-strike-and-tool-animation-review.md) | codex | T-117 |
| T-137 | [Fixed top-down camera as the default again](todo/T-137-fixed-top-down-camera-default.md) | codex | none |
| T-138 | [Four-gate animation pipeline and key-pose sheets](todo/T-138-animation-gates.md) | claude | none |
| T-139 | [Golden move: Gentle Palm finisher through the four gates](todo/T-139-golden-move-double-palm.md) | claude | T-138, T-127 |
| T-140 | [Cut the Y tool link; tools act on B only](todo/T-140-tools-on-b-only.md) | codex | T-127 |
| T-141 | [Design docs v0.6: fixed camera, one moveset, tools on B](todo/T-141-design-docs-v06.md) | claude | T-136 |
| T-142 | [Design the first nature boons](todo/T-142-nature-boons-design.md) | claude | T-141 |

## In Progress

| ID | Task | Owner | Depends on | Status |
|---|---|---|---|---|
| T-044 | [Annotate taiko shamisen track and extract gameplay samples](in-progress/T-044-taiko-shamisen-samples.md) | codex | none | review |
| T-136 | [Record the fixed-camera direction and plan the next tickets](in-progress/T-136-v06-direction.md) | claude | none | review |

## Cancelled

| ID | Task | Owner |
|---|---|---|
| T-028 | [Learnable hand-sign gestures and prepared ninjutsu](cancelled/T-028-gesture-weaving.md) (superseded by decision 39) | codex |
| T-041 | [Motion-capture pilot: light_1 from a real roundhouse kick](cancelled/T-041-mocap-kick-pilot.md) | claude |
| T-037 | [Cloth-ready poncho and scarf (real cloth simulation)](cancelled/T-037-cloth-ready-garments.md) | claude |
| T-066 | Dynamic camera framing (dropped; the human keeps the static camera) | — |

## Completed

T-027, T-028, T-029 and T-032 were each used twice. Tell those tickets apart by title.

| ID | Task | Owner |
|---|---|---|
| T-134 | [Run posture on the game clock, smooth stride on cuts, live lab readout](completed/T-134-run-posture-clock-and-readout.md) | claude |
| T-133 | [Run stride warping: slow and fast runs change step length](completed/T-133-run-stride-warp.md) | claude |
| T-132 | [Run posture 2: turn follow-through and speed posture](completed/T-132-run-turn-and-speed-posture.md) | claude |
| T-131 | [Run posture layer: bank, plunge and rear-up on a spring](completed/T-131-run-posture-layer.md) | claude |
| T-130 | [Player jump, landing and low-swipe avoidance](completed/T-130-player-jump-land.md) | codex |
| T-129 | [Slime low swipe and directional telegraph](completed/T-129-slime-low-swipe.md) | codex |
| T-128 | [Chibi slime body, jelly material and locomotion](completed/T-128-slime-foundation.md) | codex |
| T-127 | [Retire the Wind Step kicks from play](completed/T-127-retire-wind-step.md) | claude |
| T-126 | [Nature VFX material base and per-nature hit effects](completed/T-126-nature-vfx-materials.md) | claude |
| T-125 | [Roundhouse and hit-spark audition](completed/T-125-animation-fx-audition.md) | codex |
| T-124 | [Fluid sword link chain](completed/T-124-fluid-sword-chain.md) | codex |
| T-123 | [Ink combat effects and Shader Lab default](completed/T-123-ink-combat-effects.md) | codex |
| T-122 | [Third-person ink-print trial](completed/T-122-third-person-ink-print.md) | codex |
| T-121 | [Soft cel rendering trial](completed/T-121-soft-cel-trial.md) | codex |
| T-120 | [Ninja tool throw target snap, facing-weighted taijutsu lock; giant shuriken dropped from play](completed/T-120-tool-throw-snap-and-facing-weighted-lock.md) | claude |
| T-117 | [Plan the character animation review](completed/T-117-animation-review-plan.md) | codex |
| T-116 | [TripoSG reference-image player model trial and playable Shader Lab option](completed/T-116-triposg-player-trial.md) | codex |
| T-115 | [Randomized combat vocals and eased attack momentum](completed/T-115-combat-vocals.md) | codex |
| T-114 | [Snappy bounding run: faster feet, sprint lean, tucked arms; 9 m/s, zoom 11, 960x540 defaults](completed/T-114-snappy-bounding-run.md) | claude |
| T-113 | [Water Prison banded water, rising toroid and snap capture](completed/T-113-water-prison-banded-water.md) | claude |
| T-112 | [Manga screentone post-process as the default style](completed/T-112-manga-screentone-post.md) | claude |
| T-111 | [Enhancement nature models, purple smoke transformations and nature-coloured hits](completed/T-111-enhancement-nature-models.md) | codex |
| T-110 | [Hades-style taijutsu targeting (225-degree snap), longer reach and air-force effects](completed/T-110-taijutsu-range-lock-and-air-force.md) | claude / codex |
| T-109 | [Powerful running arm swings and impactful starts/stops](completed/T-109-powerful-run-arm-swing.md) | codex |
| T-108 | [Weapon cohesion pass and two-second giant-shuriken hold](completed/T-108-weapon-cohesion-pass.md) | codex |
| T-107 | [Shader Lab usability and HUD shortcuts](completed/T-107-shader-lab-usability.md) | claude / codex |
| T-106 | [v0.5 Combat, HUD & Shader Lab Cohesion Pass](completed/T-106-v05-cohesion-pass.md) | gemini |
| T-091 | [Fire jutsu: Furnace Breath](completed/T-091-furnace-breath.md) | gemini |
| T-093 | [Lightning jutsu: Storm Rush](completed/T-093-storm-rush.md) | gemini |
| T-088 | [Fire enhancement: Combustion](completed/T-088-fire-combustion.md) | gemini |
| T-089 | [Water enhancement: Chakra Flow](completed/T-089-water-chakra-flow.md) | gemini |
| T-090 | [Lightning enhancement: Overcharge](completed/T-090-lightning-overcharge.md) | gemini |
| T-092 | [Water jutsu: Water Prison](completed/T-092-water-prison.md) | gemini |
| T-080 | [v0.5 controls, light chain and run picker](completed/T-080-v05-controls-and-chain.md) | codex / claude |
| T-081 | [Hit classes, enemy state and enhancement stacks (core)](completed/T-081-hit-classes-and-enemy-state.md) | claude |
| T-038 | [Animation and combat feel in the shader lab](completed/T-038-animation-combat-feel.md) | claude |
| T-065 | [Melee aim assist and forgiving player hitboxes](completed/T-065-melee-aim-assist-and-hitboxes.md) | claude |
| T-078 | [Dash rework: powerful lunge, skid stop, purple smoke and ghost trail](completed/T-078-dash-lunge-smoke-ghost-trail.md) | claude |
| T-102 | [Giant shuriken LT: wire-steer stance](completed/T-102-giant-shuriken-wire-stance.md) | gemini |
| T-101 | [Giant shuriken B: slow throw and catch animations](completed/T-101-giant-shuriken-throw-animation.md) | gemini |
| T-100 | [Giant shuriken Y: wide sweep animation](completed/T-100-giant-shuriken-sweep-animation.md) | gemini |
| T-063 | [Readable enemy telegraphs, threat hierarchy, recovery and shared movement](completed/T-063-enemy-telegraphs-and-recovery.md) | codex |
| T-083 | [Ninja tools 2: giant shuriken with wire, sword with twin spin](completed/T-083-giant-shuriken-wire-and-sword.md) | codex |
| T-104 | [Sword B: twin spin animation](completed/T-104-sword-twin-spin-animation.md) | claude |
| T-103 | [Sword Y: main-blade (jian) strike animation](completed/T-103-sword-strike-animation.md) | claude |
| T-099 | [Shuriken B: rapid throw animation](completed/T-099-shuriken-throw-animation.md) | claude |
| T-098 | [Shuriken Y: quick slash animation](completed/T-098-shuriken-slash-animation.md) | claude |
| T-097 | [Kunai B: throw animation](completed/T-097-kunai-throw-animation.md) | claude |
| T-096 | [Kunai Y: stronger melee link animation](completed/T-096-kunai-link-animation.md) | claude |
| T-082 | [Ninja tools 1: tool data, ammo, kunai and shuriken](completed/T-082-ninja-tools-kunai-shuriken.md) | codex |
| T-105 | [Ronin posture and a sleeker silhouette](completed/T-105-ronin-posture.md) | claude |
| T-095 | [Ninja tool attachment rig: grips, carry spots and wire hookup](completed/T-095-tool-attachment-rig.md) | claude |
| T-086 | [Jutsu system scaffolding](completed/T-086-jutsu-system.md) | gemini |
| T-085 | [Enhancement system scaffolding](completed/T-085-enhancement-system.md) | gemini |
| T-094 | [Ninja tool 3D models and shuriken wire physics](completed/T-094-ninja-tool-models.md) | claude |
| T-084 | [Weaving v0.5: three word slots, enhancement words and power words](completed/T-084-weaving-word-slots.md) | gemini |
| T-087 | [Pixel-art resolution & advanced rendering experiments](completed/T-087-pixel-render-experiments.md) | gemini |
| T-079 | [Combat model spec: enemy states, hit resolution and crowd control](completed/T-079-combat-model-spec.md) | claude |
| T-077 | [Design v0.4 reconciliation, ticket cleanup and Shader Lab consolidation](completed/T-077-docs-v04-and-lab-cleanup.md) | claude |
| T-072 | [Static-button chakra jutsu and 4-sign chakra-word weaving buffs](completed/T-072-chakra-words-and-static-jutsu.md) | gemini |
| T-064 | [Layered impact feedback: flash, shake classes, rumble, per-style VFX, settings](completed/T-064-layered-impact-feedback.md) | claude |
| T-062 | [Enemy hit reactions and hit states](completed/T-062-enemy-hit-reactions.md) | codex |
| T-061 | [Eased hit stop and one time-dilation system](completed/T-061-eased-hit-stop-and-time-dilation.md) | codex |
| T-073 | [Stepped lighting, edge highlights, and fireflies](completed/T-073-pixel-lighting-fireflies.md) | codex |
| T-076 | [Organize task board folders](completed/T-076-task-board-folders.md) | codex |
| T-075 | [Close out approved tickets](completed/T-075-ticket-closeout.md) | codex |
| T-074 | [Systems design philosophy](completed/T-074-systems-design-philosophy.md) | codex |
| T-071 | [Hand-sign weaving animations (prayer clap + 4 directional seals) and upper-body weave layer](completed/T-071-weave-sign-animations.md) | gemini |
| T-068 | [Lab and animation list cleanup: base clips and the two styles only](completed/T-068-lab-animation-cleanup.md) | claude |
| T-067 | [Combat animation principles and review checklist](completed/T-067-combat-animation-checklist.md) | claude |
| T-060 | [Snappy attack startup, defensive cancels and input priority](completed/T-060-snappy-startup-and-cancels.md) | gemini |
| T-047 | [Ronin Shinobi build plan](completed/T-047-ronin-shinobi-plan.md) | claude |
| T-046 | [Base body with the new skeleton (rig only)](completed/T-046-base-body-rig.md) | claude |
| T-045 | [Use the motion capture to find what the model is missing](completed/T-045-mocap-body-gap.md) | claude |
| T-040 | [Animation review mode in the shader lab](completed/T-040-lab-review-mode.md) | claude |
| T-070 | [Recorded weave sound effects](completed/T-070-weave-audio.md) | codex |
| T-069 | [Soft, floaty cloth on the coat and scarf (bone-chain physics)](completed/T-069-soft-cloth-chains.md) | claude |
| T-059 | [Ninja-run locomotion for the Ronin Shinobi](completed/T-059-ninja-run-locomotion.md) | claude |
| T-054 | [Ronin Shinobi phase 6: motion, integration and replacing the Shinobi](completed/T-054-ronin-integration.md) | claude |
| T-053 | [Ronin Shinobi phase 5: surface, patterns and chakra natures](completed/T-053-ronin-surface-natures.md) | claude |
| T-052 | [Ronin Shinobi phase 4: threading and small details](completed/T-052-ronin-threading.md) | claude |
| T-051 | [Ronin Shinobi phase 3: other cloth and leather pieces](completed/T-051-ronin-cloth-pieces.md) | claude |
| T-049 | [Ronin Shinobi phase 1: cloth layers](completed/T-049-ronin-cloth-layers.md) | claude |
| T-058 | [Spark (lightning) becomes violet, VFX included](completed/T-058-spark-violet.md) | claude |
| T-057 | [v3 Tranquil Mountain Rain Drum, Flute & Taiko Soundtrack](completed/T-057-v3-mountain-rain-soundtrack.md) | gemini |
| T-050 | [Ronin Shinobi phase 2: armour](completed/T-050-ronin-armour.md) | claude |
| T-056 | [Wire Ronin Shinobi model into shader lab and main game](completed/T-056-wire-ronin-model.md) | gemini |
| T-055 | [Document stance progression trees, stance orbs, and 4-jutsu starting loadout](completed/T-055-stance-progression-trees.md) | gemini |
| T-048 | [Ronin Shinobi phase 0: foundations and whole-outfit blockout](completed/T-048-ronin-foundations.md) | codex / claude |
| T-042 | [Recorded melee hit sounds](completed/T-042-recorded-hit-sounds.md) | codex |
| T-043 | [Code-as-DAW 5-stem music pipeline and adaptive Godot audio engine](completed/T-043-adaptive-music-pipeline.md) | gemini |
| T-001 | [Install GUT + test runner](completed/T-001-gut-setup.md) | codex |
| T-002 | [Core data resources](completed/T-002-data-resources.md) | claude |
| T-003 | [Jutsu matcher + tests](completed/T-003-jutsu-matcher.md) | claude |
| T-004 | [Controller support + weave input + Weave Lab](completed/T-004-weave-input.md) | claude |
| T-005 | [Grey-box room, camera, movement, aim + dash](completed/T-005-room-player.md) | codex |
| T-006 | [Jutsu spawner + Bullet and Wall shapes](completed/T-006-jutsu-spawner.md) | claude |
| T-007 | [Grunt enemy + room encounter waves](completed/T-007-grunt-encounters.md) | codex |
| T-009 | [Render Phase 1, foundation](completed/T-009-render-pipeline.md) | gemini |
| T-010 | [Render Phase 2, artistic lighting](completed/T-010-render-lighting.md) | gemini |
| T-011 | [Render Phase 3, environment lighting](completed/T-011-render-environment.md) | gemini |
| T-012 | [Render Phase 4, illustrative edges, rim and specular](completed/T-012-render-edges.md) | gemini |
| T-014 | Ninja-wizard model studies (tag `archive/T-014-ninja-wizards`) | codex |
| T-015 | [Shinobi model cleanup + design refocus](completed/T-015-shinobi-refocus.md) | claude |
| T-016 | [Chakra bar + chakra flow](completed/T-016-chakra-bar.md) | codex |
| T-017 | [Taijutsu combo tree + player combat state machine](completed/T-017-taijutsu.md) | gemini |
| T-018 | [Rig + placeholder animations for the Shinobi Mage](completed/T-018-shinobi-rig.md) | codex |
| T-019 | [Shinobi model in the render pipeline + nature colors](completed/T-019-shinobi-render.md) | gemini |
| T-020 | Repo cleanup after the refocus | claude |
| T-021 | Design v0.3: taijutsu styles, chakra bar, jutsu recipes, nature verbs | claude |
| T-022 | [Nature verbs](completed/T-022-nature-verbs.md) | claude |
| T-023 | [Combat HUD](completed/T-023-combat-hud.md) | gemini |
| T-025 | [Render pipeline review fixes (T-009..T-012, T-019)](completed/T-025-render-review-fixes.md) | gemini |
| T-026 | [Atmospheric Lighting, Water/Mist/Distortion Shaders & Toggleable Visual Settings](completed/T-026-visual-atmosphere-and-toggles.md) | gemini |
| T-027 | [Arena camera angle and respawn key](completed/T-027-camera-respawn.md) | codex |
| T-027 | [Live Hot-Reloading Shader Lab Window](completed/T-027-live-shader-lab.md) | gemini |
| T-028 | [Sakuga Mae Geri Charged Heavy Animation & Physical Motion-Smear Shader](completed/T-028-sakuga-charged-kick.md) | gemini |
| T-029 | [Fluid character animation, reactive cloth and impactful combat (superseded by T-038)](completed/T-029-fluid-combat-animation.md) | codex |
| T-029 | [Wind Step Sakuga Light Combo (Mawashi Geri R/L + 360° Ushiro Mawashi Geri)](completed/T-029-wind-step-sakuga-light-combo.md) | gemini |
| T-030 | [GPU cloth trial (go / no-go)](completed/T-030-cloth-trial.md) | claude |
| T-031 | [Spring-bone follow-through for the poncho and scarf](completed/T-031-spring-bone-cloth.md) | claude |
| T-032 | [Deterministic free attack chaining](completed/T-032-fluid-taijutsu.md) | codex |
| T-033 | [Two martial arts animation libraries](completed/T-033-martial-animation-library.md) | codex |
| T-034 | [Rigged melee exchanges and contact feedback](completed/T-034-melee-exchanges.md) | codex |
| T-035 | [Woven elemental infusion and integrated combat lab](completed/T-035-woven-infusion.md) | codex |
| T-036 | [Fluid combat in the live shader lab](completed/T-036-shader-lab-combat.md) | codex |
| T-039 | [Tie character movement facing to left stick / WASD](completed/T-039-movement-facing.md) | gemini |

## Ideas without tickets

- Flash jutsu (third shape); how forbidden jutsu are cast now that twin weave empowers chakra
  words.
- Nature reactions (Steam, Conduct, Burst); ground effects and on-hit verbs for Stone and Gale.
- Stone Fist stance; a dedicated Gentle Palm heavy.
- Run structure: floors of shuffled rooms + boss, shop room, gold, room rewards (seal scrolls,
  rank-ups, techniques, chakra).
- Stance trees and stance orbs; run-start loadout of up to 4 jutsu (decision 38).
- Give breakables their own collision layer (they share layer 6 with ground effects).
- Remove the legacy `JutsuMatcher` and `JutsuDef.recipe`.
