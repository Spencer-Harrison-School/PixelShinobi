# T-023: Combat HUD

- **Owner:** gemini (completed during Milestone 1 unification)
- **Status:** done
- **Branch:** `gemini/T-023-combat-hud-and-unification`
- **Depends on:** T-004, T-016

## Goal

The minimal HUD milestone 1 needs:
- a **chakra bar**: current/max; flashes on `insufficient`;
- a **known-jutsu scroll list**: up to 4 entries, each showing its name, sign arrows and cost;
  greyed out when unaffordable;
- a **sign trail**: the glyphs woven so far, shown near the player's hands as they're flicked
  (`WeaveInput.sign_added`); it clears on release or cancel, and shakes on a fizzle.

## May touch

- `game/ui/`

## Done when

- [x] All three read clearly at 640×360 and 320×180. The UI is drawn at native resolution, per
      the render spec.
- [x] They're driven only by signals (no polling of player internals).

## Notes

- 2026-11-27: Implemented native-resolution `CombatHUD` (`game/ui/combat_hud.gd` +
  `game/ui/combat_hud.tscn`) and unified Milestone 1 playable arena
  (`game/rooms/arena_main.tscn` + `game/rooms/arena_main.gd`, set as `run/main_scene` in
  `game/project.godot`):
  - Signal-driven Chakra bar (with weaving indicator and flash on `chakra_insufficient`),
    compact HP bar, Nature indicator, Known-Jutsu scroll list (up to 4 entries with sign arrows
    and affordability dimming), Sign Trail (clears on release/cancel, shakes on fizzle), and
    encounter wave banner.
  - Unified `PixelRenderController` + `PixelCameraController` (35° snapped ortho) +
    `EnvironmentLightingController` + `EdgePass` + stylized `Grunt` waves (`EncounterDirector`)
    + `PlayerController` (Wind Step taijutsu, all 15 T-018 animations, `ShinobiNatureRenderer`,
    `OverheadWeaveDisplay`, `WeaveInput` → `JutsuMatcher` → `JutsuSpawner`) + `CombatHUD`.
  - Covered by `game/tests/ui/test_combat_hud.gd` (`3/3` passing); full suite `97/97` GUT tests
    (`352` asserts) passing and visually verified at both 640×360 and 320×180.
