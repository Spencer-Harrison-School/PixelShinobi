# T-002: Core data resources

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-002-data-resources`
- **Depends on:** none

## Goal

Create the `Resource` classes from `docs/tech/architecture.md`:
- saved resources: `Nature`, `Rune`, `RuneModifier`, `SealTechnique`, `EnemyDef`,
  `TaijutsuDef`, `Palette`;
- `SpellSpec` and `WeaveResult` (RefCounted, not saved).

Add starter `.tres` files for the Tide nature, the ↑ Bolt and ↓ Seal runes, and a default
3-hit taijutsu string.

## May touch

- `game/core/`
- `game/data/`

## Done when

- [ ] All classes have `class_name`, static types and exported tunables.
- [ ] These load: `data/natures/tide.tres`, `data/runes/bolt.tres`, `data/runes/seal.tres`,
      `data/taijutsu/basic_string.tres`.
- [ ] `Nature` covers the mark, taijutsu finisher effect, dash effect, ground effect and
      per-form overrides (no auto-cast fields).
- [ ] The project imports headless with no errors.

## Notes
