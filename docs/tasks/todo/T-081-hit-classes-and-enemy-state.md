# T-081: Hit classes, enemy state and enhancement stacks (core)

- **Owner:** claude
- **Status:** todo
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

- [ ] `Hit` carries a **hit class** (direct, jutsu, after-effect). Every existing source sets
  one: taijutsu, nature-verb effects, chakra-word effects.
- [ ] **Enemy state component:**
  - stunned and trapped timers, following T-079's rules for refreshing and combining;
  - queries such as `can_act()`;
  - unit tests.
- [ ] **Stack component (pure, no nodes):**
  - count 0–3, the decay timer, the payoff signal at 3, then reset;
  - it ignores after-effect hits;
  - unit tests for decay, payoff and the after-effect rule.
- [ ] **Enemies use both components:**
  - A stunned or trapped Grunt stops acting.
  - Damage and hit reactions follow T-079's per-state table.
- [ ] **Debug pips:** up to 3 pips in the nature color above tagged enemies. A temporary readout
  is fine, but it must work in the arena.
- [ ] All tuning values are exported resource fields.
- [ ] Tests pass headless; checked in the Shader Lab and the arena.

## Notes

Nature-specific payoffs (explosions, chakra, speed) are T-085. This ticket only needs a test
payoff to prove the signal.
