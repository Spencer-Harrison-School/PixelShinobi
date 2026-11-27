# T-017: Taijutsu combo tree + player combat state machine

- **Owner:** gemini (reassigned by human for Milestone 1 unification)
- **Status:** done
- **Branch:** `gemini/T-017-taijutsu`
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

- [x] Every transition is explicit, and the pure parts (combo routing, cancel windows) have
      unit tests.
- [x] Wind Step plays all 5 tree entries with placeholder timing (no animation needed).
- [x] Weave states pause chakra recharge; a released weave casts through
      `JutsuMatcher` → `ChakraBar.spend` → `JutsuSpawner`, or fizzles.
- [x] Animation hooks are named per move, ready for T-018.

## Notes

- 2026-11-27: Implemented full taijutsu combo tree, explicit player combat state machine,
  T-018 animation wiring, and overhead weaving display on `gemini/T-017-taijutsu`:
  - `game/core/combat/taijutsu_router.gd` (`TaijutsuRouter`): pure RefCounted combo router
    handling all 5 Wind Step entries (`X X X`, `X X Y`, `X Y`, `Hold Y`, `Dash → X`), cancel
    windows, input buffering, dash-recovery cancel, and `rhythm_window` tracking for Flowing
    Palm. Covered by `game/tests/core/test_taijutsu_router.gd` (`8/8` passing).
  - `game/core/combat/melee_hitbox.gd` (`MeleeHitbox`): 3D oriented box overlap against layer 3
    (`enemies`) delivering shared `Hit` payloads and finisher-scaled `NatureVerbs` +
    `GroundPatch` spawns.
  - `game/actors/player/player_animator.gd` (`PlayerAnimator`): wires all 15 T-018 animation
    clips (`idle`, `run`, `dash`, `light_1..3`, `launcher`, `guard_break`, `charged_heavy`,
    `dash_strike`, `weave`, `twin_weave`, `cast_release`, `hit`, `death`) + `ShinobiNatureRenderer`.
  - `game/actors/player/overhead_weave_display.gd` (`OverheadWeaveDisplay`): animated 3D chakra
    halo + billboarded sign glyphs floating above the Shinobi Mage's head with pop-in, cast
    flare, and fizzle shake animations.
  - `game/actors/player/player_controller.gd` + `player.tscn`: explicit state machine
    (`MOVE`, `DASH`, `ATTACK`, `WEAVE`, `TWIN_WEAVE`, `HIT_STUN`, `DEAD`), melee slash VFX,
    contact shadow, and `SubViewport`-aware mouse aim (`PixelRenderController.screen_to_world_viewport_pos`).
  - Verified Godot 4.7.2 `--import` and `94/94` GUT tests (`341` asserts, 0 orphans).
