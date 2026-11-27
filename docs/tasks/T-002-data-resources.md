# T-002: Core data resources

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-002-data-resources`
- **Depends on:** none

## Goal

Create the `Resource` classes from `docs/tech/architecture.md`:
- saved resources: `Nature`, `JutsuDef`, `ScrollDef`, `TaijutsuStyle`, `TaijutsuMove`,
  `EnemyDef`;
- runtime data (RefCounted): `WeaveResult`, `JutsuCast`.

Add milestone-1 starter data:
- natures: Ember and Tide (verbs plus the colors from `art/characters/shinobi/palettes.json`);
- jutsu: Bullet (↑ →) and Wall (↓ ↓ ←);
- a Wind Step style (X X X, X X Y, X Y, dash → X, hold Y).

## May touch

- `game/core/`
- `game/data/`

## Done when

- [ ] All classes have `class_name`, static types and exported tunables.
- [ ] These load: `data/natures/ember.tres`, `data/natures/tide.tres`,
      `data/jutsu/bullet.tres`, `data/jutsu/wall.tres`, `data/taijutsu/wind_step.tres`.
- [ ] Signs are an enum (`UP`, `RIGHT`, `DOWN`, `LEFT`) shared by all of the code.
- [ ] The project imports headless with no errors.

## Notes
