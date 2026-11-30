# T-083: Ninja tools 2: giant shuriken with wire, sword with twin spin

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-083-giant-shuriken-wire-and-sword`
- **Depends on:** T-082

## Goal

Add the last two tools on top of T-082's tool data and ammo system:
- the giant shuriken, with its LT wire steering;
- the dual-wield sword, with its twin spin.

## May touch

- `game/core/combat/`: wire steering, twin spin
- `game/data/tools/`
- `game/actors/player/player_controller.gd`, `player_animator.gd`
- `game/ui/combat_hud.*`
- `game/tests/`

## Done when

- [ ] **Giant shuriken: Y** is a wide melee sweep (AoE).
- [ ] **Giant shuriken: B**
  - throws one slow ranged AoE shuriken (ammo 1);
  - it comes back by itself at the end of its flight;
  - if it stops against a wall, walk over it or wait for its recharge.
- [ ] **Wire:**
  - While the giant shuriken is in flight, **holding LT** lets the right stick steer it.
  - Steering bends its path with inertia (exported tuning).
  - The left stick still moves the player.
  - Flight ends at a wall, at lost momentum, or at **6 s**.
  - **Releasing LT drops the wire** and the shuriken comes back.
- [ ] **Sword: Y** is a main-blade link with more reach and commitment than taijutsu.
- [ ] **Sword: B (twin spin):**
  - moves **half the dash distance**;
  - deals circular AoE damage over its duration;
  - **invulnerable only while spinning**, not during startup or recovery;
  - the dash cancels its recovery.
- [ ] **Twin spin charge:** one charge, recharging over 2.5–3 s on T-082's ammo component.
- [ ] All hits are direct hits. The chain resumes after Y and B.
- [ ] Both tools are selectable in the run picker; checked in the Shader Lab and the arena.

## Notes

Placeholder animation is fine; the dual-wield set and sheathing are round 2. Test the wire with
a controller: the open question is whether the right thumb can get back to the face buttons
quickly enough.
