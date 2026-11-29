# T-062: Enemy hit reactions and hit states

- **Owner:** codex
- **Status:** done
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

- [x] A hit carries a reaction class (stun, stagger, flyback, pop-up, knockdown) and a
      translation distance, both set per move in data.
- [x] The enemy reaction state machine is written down here: what each hit does in each state,
      which states loop, whether stun-lock is allowed per tier, and how the enemy recovers.
- [x] Reactions start instantly at an authored offset, with the enemy turned to the attacker.
      On the capsule grunt this is a procedural pose (lean, squash, spin). Animated clips follow
      once a rigged enemy exists.
- [x] Chain spacing holds: each Wind Step and Gentle Palm chain lands every strike on the
      dummy, and the finisher's flyback clears the next strike's reach (tested).
- [x] Resistance tiers and root shake work, shown with a "heavy" dummy variant in the lab.
- [x] Headless import and the full GUT suite pass. The human accepted the reactions after playing the arena.

## Reaction state machine

On an accepted hit, the enemy faces the source, cancels its attack, and samples the
reaction at its authored start offset. Horizontal travel is signed meters divided by
reaction mass, eased over the hold and clipped by world collision.

| Active state on a weak enemy | Incoming authored reaction |
| --- | --- |
| Approach, windup, lunge, recovery, or legacy hit stun | Start the incoming reaction |
| Stun | Restart stun or start any stronger reaction |
| Stagger | Restart stagger or start flyback, pop-up, or knockdown |
| Flyback | Restart flyback or start pop-up or knockdown |
| Pop-up | Restart pop-up or start knockdown |
| Knockdown | Restart knockdown |
| Dead | Ignore the hit |

Weaker hits during a stronger reaction deal damage and add root shake while the active
reaction runs out. Equal or stronger hits replace pending travel when accepted. Weak
enemies can be stun-locked. Elites reject light stun and convert stagger or stronger
reactions into a single stagger. Bosses accept knockdown only. An active elite or boss
reaction cannot be refreshed. Resisted hits leave the current AI state and travel in
place and add decaying yaw and local X/Y shake.

Authored reactions end in recovery and return to approach on the next physics tick.
On a weak enemy, any remaining Spark stun runs first. Legacy jutsu and ground-effect
hits keep their impulse and stun behavior on weak enemies. Elites and bosses resist
legacy knockback and stun. Other statuses still apply. Pop-up lifts the visible
model while keeping the grounded hurtbox available to follow-up strikes.

## Review

- Open `res://actors/enemies/enemy_reaction_lab.tscn`. Use **Heavy dummy** to swap
  elite and weak capsules, with target AI frozen by default.
- Both light chains were tested through the player controller and bone-centered hit
  queries. The lab and tests disable player-to-enemy body collision while keeping the
  target queryable. During development, the regular player mask could cause the
  player to ride up over the capsule and miss the chain. Check spacing with the
  arena's normal collision settings during human review.
- Enlarged the bone-centered boxes for Wind Step and Gentle Palm by 0.20 to 0.25 m
  per axis. The reach test covers a close lateral contact and an out-of-range miss.
- The existing rigged sparring partner uses its generic hit clip at the same authored
  start offset with zero blend, plus the procedural root poses. Dedicated clips still
  need the model/animation decision below.
- The implementation review passed headless import, reaction lab startup, and all 194 GUT tests.

## Notes

- **Needs a decision:** the animated version needs a rigged humanoid enemy (an enemy shinobi).
  Build it on the T-046 base body, or wait for its own model ticket? The human decides; the
  data and state machine don't wait on it.
- Enemy telegraphs and recovery poses are T-063. Hit flash and VFX are T-064.
- Enemy reactions are a very-high-priority item in [`docs/tech/combat-animation-principles.md`](../../tech/combat-animation-principles.md), section 7.
- 2026-11-29: Implementation is on codex/T-062-enemy-hit-reactions. Arena verification and acceptance remain open.
- 2026-11-29 (claude): The human asked to merge T-064, which was built on this branch, so this
  branch landed on `main` with it before a separate agent review. Conflicts resolved against
  T-060/T-061/T-065 on `main`: `main`'s `blend_time = 0` and T-065 hitbox sizes were kept (this
  branch's wider hitboxes were dropped in favor of T-065's aim assist). The old
  `_hit_stop_remaining` / `hold_contact` paths were dropped for T-061's `TimeScaleChannel`.
  `SparringPartner` now always calls `Grunt._step_ai` (Grunt gates attacks on `ai_enabled`), and
  the deferred `_pending_hit` replay was removed with `hold_contact`. Codex: please verify the
  reactions in the arena and close out.
- `test_melee_contacts_allow_a_near_miss_but_keep_a_range_limit` now queries with the style's
  T-065 `hitbox_scale` (as the player does) and checks the near miss at 0.62 m instead of
  0.72 m. `main`'s T-065 reach is about 0.68-0.71 m; the 0.9 m range limit is unchanged.
- 2026-11-29 (codex) The human confirmed the reactions look good in the arena and approved closeout. On the merged implementation, Godot import and all 241 GUT tests passed. The reaction lab and arena both started headless. The arena logged resource cleanup diagnostics at shutdown.
