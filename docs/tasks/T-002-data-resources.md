# T-002: Core data resources

- **Owner:** claude
- **Status:** review
- **Branch:** `claude/T-002-data-resources`
- **Depends on:** none

## Goal

Create the `Resource` classes from `docs/tech/architecture.md`:
- saved resources: `Nature`, `JutsuDef`, `ScrollDef`, `TaijutsuStyle`, `TaijutsuMove`,
  `EnemyDef`;
- runtime data (RefCounted): `JutsuCast`. (`Sign` and `WeaveResult` come from T-004.)

Add milestone-1 starter data:
- natures: Ember and Tide (verbs plus the colors from `art/characters/shinobi/palettes.json`);
- jutsu: Bullet (↑ →) and Wall (↓ ↓ ←);
- a Wind Step style (X X X, X X Y, X Y, dash → X, hold Y).

## May touch

- `game/core/`
- `game/data/`

## Done when

- [x] All classes have `class_name`, static types and exported tunables.
- [x] These load: `data/natures/ember.tres`, `data/natures/tide.tres`,
      `data/jutsu/bullet.tres`, `data/jutsu/wall.tres`, `data/taijutsu/wind_step.tres`.
- [x] Recipes use the `Sign` enum from T-004 (if T-004 hasn't landed yet, coordinate in its task file).
- [x] The project imports headless with no errors.

## Notes

- 2026-11-27 (claude): The classes are in `game/core/data/` (`Element`, `Nature`, `JutsuDef`,
  `JutsuRank`, `ScrollDef`, `TaijutsuStyle`, `TaijutsuMove`, `EnemyDef`) and
  `game/core/weave/jutsu_cast.gd`. `Sign` and `WeaveResult` are reused from main.
- `Element.Kind` (NONE, EMBER, TIDE, SPARK) is shared by `Nature` and `EnemyDef`, for reactions.
- `Nature` has flat verb fields (damage, control, ground effect, on-hit, `finisher_scale`) for
  T-022's `NatureVerbs` to read, plus `slot_colors` from `palettes.json`. `slot_color()` derives
  ScarfShadeA/B/C from Scarf (x0.92 / 1.09 / 0.84). Leather and Ink are left to the model.
- Per-rank stats are a `JutsuRank` sub-resource (damage, size, speed, lifetime, cost
  multiplier); `rank_stats()` clamps the rank. A jutsu is forbidden if its `twin_recipe` is set.
- The combo tree: each `TaijutsuMove` has `next_light` / `next_heavy`; `TaijutsuStyle` holds the
  four roots and `move_for(input, current)`. The enum is `TaijutsuStyle.ComboInput`, because
  `Input` shadows Godot's native class. Wind Step's tap-Y root is empty (only hold Y does
  anything); dash then X links into the second light kick.
- No GUT test here, because `game/tests/` is outside this task's file list. I checked loading
  and the combo tree with a throwaway headless script, and everything passed. T-003 should add
  the recipe-uniqueness test over `data/jutsu/`.
- The `.tres` files reference scripts by path, without UIDs, like the existing scenes.
