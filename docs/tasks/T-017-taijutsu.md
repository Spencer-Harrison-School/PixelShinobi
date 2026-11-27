# T-017: Taijutsu combo tree + player combat state machine

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-017-taijutsu`
- **Depends on:** T-002, T-005, T-016

## Goal

Build the player's combat state machine (move, dash, attack(move), weave, twin weave,
hit-stun) and data-driven taijutsu (`docs/design/01-combat-and-magic.md` §2):
- light and heavy inputs walk the style's combo tree within cancel windows;
- each move lunges toward `aim`;
- hits go through `take_hit` and call `ChakraBar.flow`;
- finishers apply the nature's verb at taijutsu scale;
- dash cancels recovery; dash → X does a dash strike; hold Y charges.

Milestone 1 ships **Wind Step** only. The move format must also carry a rhythm window, for
Flowing Palm later.

## May touch

- `game/actors/player/` (except `model/`)
- `game/core/combat/` (hitbox and damage helpers)
- `game/data/taijutsu/`
- `game/tests/`

## Done when

- [ ] Every transition is explicit, and the pure parts (combo routing, cancel windows) have
      unit tests.
- [ ] Wind Step plays all 5 tree entries with placeholder timing (no animation needed).
- [ ] Weave states pause chakra recharge; a released weave casts through
      `JutsuMatcher` → `ChakraBar.spend` → `JutsuSpawner`, or fizzles.
- [ ] Animation hooks are named per move, ready for T-018.

## Notes
