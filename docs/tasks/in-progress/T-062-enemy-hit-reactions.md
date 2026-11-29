# T-062: Enemy hit reactions and hit states

- **Owner:** codex
- **Status:** in-progress
- **Branch:** `codex/T-062-enemy-hit-reactions`
- **Depends on:** T-038; a rigged humanoid enemy for the animated part (see Notes)

## Goal

Hits should change what the enemy does, and the reaction should show how strong the hit was.
This was the Dreamscaper talk's biggest investment and is our biggest gap: the grunt today is
a capsule with one `HIT_STUN` state and a knockback push. Light and heavy hits differ only in
shake and hold length.

## Techniques from the talk to use

- **Instant reactions.** No blend into a hit reaction. Jump straight into it, and start partway
  in (a per-reaction start offset) so the pose change itself reads as the impact.
- **Turn the enemy to face the attacker on hit**, so one front reaction covers all directions.
- **Hit states**, each with a gameplay purpose:
  - stun: short, the default for light hits
  - stagger: longer; lets the player switch target or follow up
  - flyback: big push that resets spacing, used for chain finishers
  - pop-up: airborne and open to follow-ups, which rewards pressing the advantage
  - knockdown: on the floor, without much push
- **Hit translation as data.** Each move sets how far the enemy is pushed (toward or away),
  so chains keep the next strike in range until a finisher deliberately breaks spacing. This
  replaces raw knockback for melee.
- **Mass and resistance.** The same hit moves a small enemy more than a big one. Resistance
  tiers (weak enemies stun-lock; elites only stagger; bosses ignore most interrupts) come from
  `EnemyDef` data, so mission rank can raise them instead of only raising health.
- **Procedural root shake** (yaw and X/Y) for enemies that resist a reaction, so they still
  look hit without being interrupted. The visual reaction is kept apart from the gameplay
  interrupt.
- **Layered extras later:** flyback into other enemies or walls, juggle damage building on
  pop-ups, knockdown splash. Note these here; don't build them in this ticket.

## May touch

- `game/core/combat/hit.gd`, `melee_hitbox.gd`, `game/core/data/taijutsu_move.gd`, `enemy_def.gd`
- `game/data/taijutsu/*.tres`, `game/data/enemies/`
- `game/actors/enemies/`
- `game/tests/`
- `docs/tasks/in-progress/T-062-enemy-hit-reactions.md`, `docs/tasks/README.md`

## Done when

- [ ] A hit carries a reaction class (stun, stagger, flyback, pop-up, knockdown) and a
      translation distance, both set per move in data.
- [ ] The enemy reaction state machine is written down here: what each hit does in each state,
      which states loop, whether stun-lock is allowed per tier, and how the enemy recovers.
- [ ] Reactions start instantly at an authored offset, with the enemy turned to the attacker.
      On the capsule grunt this is a procedural pose (lean, squash, spin). Animated clips follow
      once a rigged enemy exists.
- [ ] Chain spacing holds: each Wind Step and Gentle Palm chain lands every strike on the
      dummy, and the finisher's flyback clears the next strike's reach (tested).
- [ ] Resistance tiers and root shake work, shown with a "heavy" dummy variant in the lab.
- [ ] Headless import and the full GUT suite pass. The human accepts it in the lab and arena.

## Notes

- **Needs a decision:** the animated version needs a rigged humanoid enemy (an enemy shinobi).
  Build it on the T-046 base body, or wait for its own model ticket? The human decides; the
  data and state machine don't wait on it.
- Enemy telegraphs and recovery poses are T-063. Hit flash and VFX are T-064.
- Enemy reactions are a very-high-priority item in [`docs/tech/combat-animation-principles.md`](../../tech/combat-animation-principles.md), section 7.
- 2026-11-29: Implementation is on codex/T-062-enemy-hit-reactions. Arena verification and acceptance remain open.
