# T-080: v0.5 controls, light chain and run picker

- **Owner:** codex
- **Status:** todo
- **Branch:** `codex/T-080-v05-controls-and-chain`
- **Depends on:** none (design v0.5 §1–§2)

## Goal

Move the player onto the v0.5 control scheme:
- left-stick aim;
- no heavy attack, twin weave or right-stick aim;
- Y, B and LT free for ninja tools.

Make the light chain keep its place through tool moves and the dash. Add a way to pick nature,
style and tool in the Shader Lab and the arena, so every later round 1 ticket can be tested.

## May touch

- `game/core/input/`
- `game/actors/player/player_controller.gd`, `player_animator.gd`, `player.tscn`
- `game/core/combat/taijutsu_selector.gd`, `taijutsu_router.gd`
- `game/core/data/taijutsu_style.gd`, `taijutsu_move.gd`
- `game/data/taijutsu/`
- `game/core/data/nature.gd` and `game/data/natures/`: display names only
- `game/render/` Shader Lab panels, and `game/ui/visual_settings_panel.*` (the F2 panel) for
  the picker
- `game/tests/`

## Done when

- [ ] **Aim:**
  - Strikes go along the left stick, or facing when the stick is released.
  - An attack's direction commits at its start.
  - The right stick no longer aims.
  - Aim assist still works from the left-stick direction.
- [ ] **Heavy removed:** the heavy input and the heavy moves are gone from both styles' data.
  Wind Step's mae geri and Gentle Palm's charged palm can stay as clips, unused.
- [ ] **Twin weave removed:**
  - The `TWIN_WEAVE` state is gone.
  - The LT + RT input is gone.
  - The empowered tier is no longer reachable.
  - `TimeScaleChannel` stays (hit stop uses it).
- [ ] **Input actions** exist for tool link (Y), tool throw (B) and wire (hold LT). They do
  nothing yet but are readable by T-082 and T-083. Keyboard and mouse get provisional bindings.
- [ ] **Light chain:**
  - An explicit chain position advances on X.
  - It is held through tool-move hooks and the dash.
  - It resets after an idle time (exported, default 0.8 s, counted only in Move; see
    `docs/tech/combat-model.md` §5) or after light 3.
  - Covered by unit tests.
- [ ] **Run picker:** choose nature (shown as Fire, Water and Lightning; code names stay), style
  and tool, in both the Shader Lab and the arena.
- [ ] Tests pass headless; checked in the Shader Lab and the arena on a controller.

## Notes

- **T-065** (aim assist) is in review and was built around right-stick aim. Coordinate in that
  ticket before changing the aim source.
- Don't rename Ember, Tide or Spark in code here; that's a separate decision.
