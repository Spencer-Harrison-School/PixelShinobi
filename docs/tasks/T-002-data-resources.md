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

- **Scope change (2026-11-27, design v0.2):** also add `TaijutsuDef` and `Palette`; drop `Hat`. Rename the twin-weave resource `Seal` to `SealTechnique` (↓ is now the *Seal* form). `Nature` loses auto-cast fields and gains taijutsu finisher and dash effects. The starter `.tres` files are Tide, Bolt (↑) and Seal (↓).
