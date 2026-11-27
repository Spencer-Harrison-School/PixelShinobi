# T-002: Core data resources

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-002-data-resources`
- **Depends on:** none

## Goal

Create the `Resource` classes from `docs/tech/architecture.md` (Nature, Rune, RuneModifier,
Seal, EnemyDef, Hat), plus `SpellSpec` and `WeaveResult` (RefCounted). Add starter `.tres` files
for the Tide nature and the ↑ Bolt and ↓ Sigil runes.

## May touch

- `game/core/`
- `game/data/`

## Done when

- [ ] All classes have `class_name`, static types and exported tunables.
- [ ] `data/natures/tide.tres`, `data/runes/bolt.tres` and `data/runes/sigil.tres` exist and
      load.
- [ ] The project imports headless with no errors.

## Notes
