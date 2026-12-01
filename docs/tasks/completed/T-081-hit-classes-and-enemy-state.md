# T-081: Hit classes, enemy state and enhancement stacks (core)

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-081-hit-classes-and-enemy-state`
- **Depends on:** T-079

## Goal

Build the core that T-079 specifies:
- hits that carry a class;
- an enemy state component for stuns and traps;
- a per-enemy stack component.

Everything is pure, tested and nature-agnostic, so tools, enhancements and jutsu plug into it.

## May touch

- `game/core/combat/` (`hit.gd`, `status_set.gd`, new components)
- `game/core/data/`: new resources for stack and crowd-control tuning
- `game/data/combat/`
- `game/actors/enemies/`: wiring the components into Grunt, Sparring Partner and the dummies
- `game/ui/`: debug pips
- `game/tests/core/`

## Done when

- [x] `Hit` carries a **hit class** (direct, jutsu, after-effect). Every existing source sets
  one: taijutsu, nature-verb effects, chakra-word effects.
- [x] **Enemy state component:**
  - stunned and trapped timers, following T-079's rules for refreshing and combining;
  - queries such as `can_act()`;
  - unit tests.
- [x] **Stack component (pure, no nodes):**
  - count 0–3, the decay timer, the payoff signal at 3, then reset;
  - it ignores after-effect hits;
  - unit tests for decay, payoff and the after-effect rule.
- [x] **Enemies use both components:**
  - A stunned or trapped Grunt stops acting.
  - Damage and hit reactions follow T-079's per-state table.
- [ ] **Debug pips:** up to 3 pips in the nature color above tagged enemies. A temporary readout
  is fine, but it must work in the arena.
- [x] All tuning values are exported resource fields.
- [ ] Tests pass headless; checked in the Shader Lab and the arena.

## Notes

Nature-specific payoffs (explosions, chakra, speed) are T-085. This ticket only needs a test
payoff to prove the signal.

### 2026-11-30 (claude)

Built:
- **`Hit`:**
  - `HitClass` (direct, jutsu, after-effect) and `ATTACK_ID`;
  - `next_attack_id()`, `class_of()`, `feeds_enhancements()` and `as_after_effect()`;
  - the optional `STACK`, `STACK_DECAY` and `STACK_COLOR` keys that T-085 sets while an
    enhancement is active.
- **Hit sources tagged:**
  - taijutsu (`MeleeHitbox`, one attack id per swing): direct;
  - `NatureVerbs` primary hits: jutsu when `is_jutsu`, otherwise direct;
  - `NatureVerbs` secondary hits, `GroundPatch` ticks and `ChakraWordEffects`: after-effect;
  - `JutsuCast` gets an attack id per cast, which Wall passes through.
- **`RehitTracker`:** the re-hit interval. It replaces the player's `_hit_targets_this_swing`.
- **`EnemyControl` + `CrowdControlProfile`** (`data/combat/crowd_control.tres`):
  - stun and trap timers that keep the longer duration;
  - trapped over stunned;
  - elite ×0.5 then 4 s immune; bosses immune.
  - Stun and trap statuses on hits route here (`HitResolution.apply_statuses`), not into
    `StatusSet`.
- **`EnhancementStacks` + `EnhancementStackProfile`** (`data/combat/enhancement_stacks.tres`):
  - the 0.25 s enhancement-hit interval per attack instance;
  - gain to 3, then payoff and reset;
  - all stacks decay together 4 s after the last gain;
  - after-effects ignored.
- **`HitResolution`:** result keys, plus `report()` to the hit's source.
- **Grunt** (and so Sparring Partner) and **TrainingDummy** now resolve in combat-model §2 order
  and report.
  - Crowd control holds hit-stun and cancels a wind-up.
  - Trapped enemies take damage and stacks and play reactions in place, with no travel or
    knockback.
  - A killing hit still adds its stack and can pay off; stacks clear after.
- **The player** re-emits results as `hit_resolved(enemy, hit, result)` for T-085.
- **`StackPips`:** a debug readout (●●○) in the stack color above Grunts and the dummy.

Tests: `tests/core/test_combat_model.gd` (17) and `tests/actors/test_hit_resolution.gd` (8).
Headless GUT: 316/316 passing.

Not done:
- **Arena check of the pips.** No hit carries a stack until T-085 sets them, so there's nothing to
  see in play yet. The pips are covered by `test_results_are_reported_to_the_source_with_stacks`.
  Check them in the arena with T-085.
- **The Shader Lab and arena check** of stuns: Spark's on-hit stun now goes through
  `EnemyControl`. The human should play it to confirm it feels the same on grunts.

Behaviour change:
- **Elites can now be stunned**, at half duration then 4 s immune. Before, they ignored stun
  statuses completely (decision 44).

- 2026-11-30 (claude, board): the human accepted this ticket as done. Moved to `completed/`.
