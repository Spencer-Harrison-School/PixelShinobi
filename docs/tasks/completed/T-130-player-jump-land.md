# T-130: Player jump, landing and low-swipe avoidance

- **Owner:** codex
- **Status:** done
- **Branch:** codex/T-130-player-jump-land
- **Depends on:** T-128; coordinate height contract with T-129

## Goal

Add a responsive player jump with authored takeoff, airborne and landing poses. Track logical jump height so sufficiently high jumps clear the slime low swipe.

## May touch

- This ticket and docs/tasks/README.md
- art/characters/ronin_shinobi/**
- game/actors/player/player_controller.gd
- game/actors/player/player_animator.gd
- game/actors/player/model/**
- game/core/input/game_input.gd
- game/core/data/animation_catalog.gd (human-approved scope addition)
- game/core/data/player_jump_profile.gd and its .uid
- game/data/player/**
- game/actors/enemies/slime/**
- game/render/shader_lab_controller.gd
- docs/decisions.md

## Done when

- [x] Record jump input and its interactions with attack, dash, weaving, hit reactions and landing in the decision log. Ask the human for any unresolved control choice before binding over an existing action.
- [x] Authored takeoff, air and landing poses preserve existing skeleton names and clips. Landing blends into idle or running and has readable weight.
- [x] Logical height drives visual elevation with a grounded shadow and stable horizontal collision footprint; jump timing and apex are Resource fields.
- [x] Low swipe connects below clearance and misses above it, using the same height contract as T-129. Other attacks retain their applicable collision behavior.
- [x] Landing/rejump, movement in air, ceilings if applicable, interruption, death and repeated inputs leave consistent state.
- [x] Verify early/on-time/late jumps over the actual swipe, including startup and landing vulnerability, in the Shader Lab and arena.
- [x] Import regenerated GLB and .uid files, run relevant existing tests, capture animation evidence, and obtain another agent review before human merge.

## Notes

The existing controller has no player jump. Treat this as a combat mechanic with explicit height-based avoidance. Preserve the approved follow camera and right-stick orbit. Use authored animation on the current Ronin skeleton; animation cannot substitute for collision rules.

## Start

Human selected L3 + C for jump, retaining current dash bindings. Based on T-129 branch, including the shared 0.65m clearance contract.

## Outcome, 2026-12-08

Human selected L3 + C, keeping A/Space dash. Added a Resource-tuned grounded jump, horizontal air steering, local-clock flight, grounded shadow, ceiling clearance checks, authored takeoff/air/landing clips and normal AnimationCatalog registration. Jump reserves combat actions until landing recovery ends. Damage interrupts the pose while flight continues, and death resets height. Decision 56 records the prototype interactions without editing locked design documents.

Model comparison against c1e0901 confirms identical mesh attributes, oriented triangle connectivity, rig nodes, material definitions, skin binds and all 38 prior clips. Three clips added. Source export used --skip-mocap-references, and all generated script UIDs are included.

Scene verification passes C/L3 input events, repeat prevention, air steering, ground body/shadow, airborne hit reaction, landing, on-time swipe clearance, early/late vulnerability, ceiling limits, within-margin ceiling rejection, off-floor rejection and death. Full GUT 596/598. The remaining two failures require humanoid arena enemies; the human requested preserving those tests. Controller hardware and human animation approval remain unverified. Existing stencil warning persists.

Reviewer review_t125 identified off-floor entry and shape-cast overlap issues, both fixed and covered by scene checks. Verification phase waits are asserted, and final review found no outstanding code issues. Source instructions, evidence and limits are in art/characters/ronin_shinobi/review/jump/README.md. Human review and merge pending.

## Human approval and merge

2026-12-08: Human reviewed the playable slime/jump sequence, said "good commit and merge to main", and authorized merging T-128 through T-130. Independent reviews passed. The two preserved humanoid-arena test assumptions remain recorded as accepted verification limitations. Controller hardware testing remains pending.
