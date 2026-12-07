# T-130: Player jump, landing and low-swipe avoidance

- **Owner:** codex
- **Status:** todo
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
- game/core/data/player_jump_profile.gd and its .uid
- game/data/player/**
- game/actors/enemies/slime/**
- game/render/shader_lab_controller.gd
- docs/decisions.md

## Done when

- [ ] Record jump input and its interactions with attack, dash, weaving, hit reactions and landing in the decision log. Ask the human for any unresolved control choice before binding over an existing action.
- [ ] Authored takeoff, air and landing poses preserve existing skeleton names and clips. Landing blends into idle or running and has readable weight.
- [ ] Logical height drives visual elevation with a grounded shadow and stable horizontal collision footprint; jump timing and apex are Resource fields.
- [ ] Low swipe connects below clearance and misses above it, using the same height contract as T-129. Other attacks retain their applicable collision behavior.
- [ ] Landing/rejump, movement in air, ceilings if applicable, interruption, death and repeated inputs leave consistent state.
- [ ] Verify early/on-time/late jumps over the actual swipe, including startup and landing vulnerability, in the Shader Lab and arena.
- [ ] Import regenerated GLB and .uid files, run relevant existing tests, capture animation evidence, and obtain another agent review before human merge.

## Notes

The existing controller has no player jump. Treat this as a combat mechanic with explicit height-based avoidance. Preserve the approved follow camera and right-stick orbit. Use authored animation on the current Ronin skeleton; animation cannot substitute for collision rules.
