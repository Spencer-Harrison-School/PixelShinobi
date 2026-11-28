# Task Board

One file per task: `T-###-slug.md`. Copy [`_TEMPLATE.md`](_TEMPLATE.md) to make a new one.
Agents update the status in both their task file and this table.

Design: `docs/design/` **v0.3** (decisions #23–33).

## Milestone 1: Grey-box brawl

Goal: one room, waves of grunts. The Shinobi Mage uses **Wind Step** taijutsu (light and heavy
combo tree, dash), a recharging **chakra bar** with chakra flow, and weaves **Bullet** and
**Wall** as **Ember** or **Tide**. Prove that **strike to fuel, weave to spend** is fun, and
that nature visibly changes a jutsu.

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-001 | [Install GUT + test runner](T-001-gut-setup.md) | codex | done | none |
| T-002 | [Core data resources](T-002-data-resources.md) | claude | done | none |
| T-003 | [Jutsu matcher + tests](T-003-jutsu-matcher.md) | claude | done | T-001, T-002, T-004 |
| T-004 | [**Controller support + weave input + Weave Lab** (human playtest with Xbox controller)](T-004-weave-input.md) | claude | done | none |
| T-005 | [Grey-box room, camera, movement, aim + dash](T-005-room-player.md) | codex | done | none |
| T-006 | [Jutsu spawner + Bullet and Wall shapes](T-006-jutsu-spawner.md) | claude | done | T-003, T-022 |
| T-007 | [Grunt enemy + room encounter waves](T-007-grunt-encounters.md) | codex | done | T-005 |
| T-016 | [Chakra bar + chakra flow](T-016-chakra-bar.md) | codex | done | T-001 |
| T-017 | [Taijutsu combo tree + player combat state machine](T-017-taijutsu.md) | gemini | done | T-002, T-005, T-016 |
| T-018 | [Rig + placeholder animations](T-018-shinobi-rig.md) | codex | done | none |
| T-019 | [Shinobi in the render pipeline + nature colors](T-019-shinobi-render.md) | gemini | done | T-009, T-002 |
| T-022 | [Nature verbs](T-022-nature-verbs.md) | claude | done | T-002 |
| T-023 | [Combat HUD](T-023-combat-hud.md) | gemini | done | T-004, T-016 |

**Start now (in parallel):** **T-004 first** (core input; needs the human with the controller), plus T-001, T-002, T-005 and T-018.
Then T-016, T-022 and T-007, then T-003, T-006, T-017 and T-023.

## Render track (Gemini, in isolated test scenes)

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-009 | [Render Phase 1: foundation](T-009-render-pipeline.md) | gemini | done | none |
| T-010 | [Render Phase 2: artistic lighting](T-010-render-lighting.md) | gemini | done | T-009 |
| T-011 | [Render Phase 3: environment lighting](T-011-render-environment.md) | gemini | done | T-010 |
| T-012 | [Render Phase 4: edges, rim, specular](T-012-render-edges.md) | gemini | done | T-010 |
| T-025 | [Render pipeline review fixes](T-025-render-review-fixes.md) | gemini | done | T-009–T-012, T-019 |
| T-026 | [Atmospheric lighting, water/mist/distortion shaders & toggleable visual settings](T-026-visual-atmosphere-and-toggles.md) | gemini | done | T-009–T-012, T-019, T-023, T-025 |

The render spec is `docs/art/rendering-spec.md`.

## Cloth

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-030 | GPU cloth trial: go/no-go (on `claude/T-030-cloth-trial`) | claude | review | none |
| T-031 | [Spring-bone follow-through for the poncho and scarf](T-031-spring-bone-cloth.md) | claude | in-progress | T-018, T-030 |
| T-032 | [Cloth-ready poncho and scarf (real cloth simulation)](T-032-cloth-ready-garments.md) | claude | todo | T-030, T-031 |

## Done

| ID | Task | Owner |
|---|---|---|
| T-014 | Ninja-wizard model studies (on `codex/T-014-ninja-wizards`) | codex |
| T-015 | [Shinobi model cleanup + design refocus](T-015-shinobi-refocus.md) | claude |
| T-020 | Repo cleanup after the refocus | claude |
| T-021 | Design v0.3: taijutsu styles, chakra bar, jutsu recipes, nature verbs | claude |

## Arena playtest adjustments

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-027 | [Arena camera angle and respawn key](T-027-camera-respawn.md) | codex | review | T-026 |

## Combat controls and presentation

Implement T-028's interaction model before finalizing T-029's animation integration.
Both require human controller acceptance and independent review before merge.

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-028 | [Learnable hand-sign gestures and prepared ninjutsu](T-028-gesture-weaving.md) | codex | todo | T-004, T-003, T-006, T-017, T-023, T-027 |
| T-029 | [Fluid character animation, reactive cloth and impactful combat](T-029-fluid-combat-animation.md) | codex | todo | T-018, T-019, T-017, T-026, T-027, T-028 |

## Milestone 2 preview (remaining work without tickets)

- Styles: Stone Fist, Flowing Palm (rhythm healing).
- Spark nature; Flash jutsu; 1 forbidden jutsu (twin weave).
- Room rewards (pick 1 of 3): jutsu scrolls, seal scrolls, rank-ups, techniques; carry limit 4.
- Floors (shuffled rooms + boss), shop room, gold.

## Fluid martial arts (human approved 2026-11-28)

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-032 | [Deterministic free attack chaining](T-032-fluid-taijutsu.md) | codex | review | T-017, T-018 |
| T-033 | [Two martial arts animation libraries](T-033-martial-animation-library.md) | codex | review | T-032 |
| T-034 | [Rigged melee exchanges and contact feedback](T-034-melee-exchanges.md) | codex | review | T-033 |
| T-035 | [Woven elemental infusion and integrated combat lab](T-035-woven-infusion.md) | codex | review | T-034 |

This direction replaces the old milestone preview of Stone Fist/Flowing Palm rhythm rewards. T-028 integration, T-029 cloth/locomotion polish, human visual acceptance and independent review remain required.

| T-036 | [Fluid combat in the shader lab](T-036-shader-lab-combat.md) | codex | done | T-027 live lab, T-032–T-035 |

T-036 is complete and approved for merge by the human. T-032–T-035 implementation is included in that merge; their remaining art/controller acceptance stays recorded in their task files. T-028 gestures and T-029 cloth/locomotion work remain separate.
