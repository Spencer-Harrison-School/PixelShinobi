# T-003: Jutsu matcher + tests

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-003-jutsu-matcher`
- **Depends on:** T-001, T-002, T-004

## Goal

Build the pure `JutsuMatcher`: a `WeaveResult` plus the carried jutsu (up to 4) gives the
matched `JutsuDef`, or a FIZZLE. See `docs/design/01-combat-and-magic.md` §5.

## May touch

- `game/core/weave/jutsu_matcher.gd`
- `game/tests/core/`

## Done when

- [ ] Tests cover:
  - an exact match;
  - a wrong sequence, which fizzles;
  - an empty weave, which does nothing (no fizzle);
  - a recipe for a jutsu that isn't carried, which fizzles;
  - a twin weave matching a forbidden jutsu's two-hand recipe;
  - a twin weave that doesn't match, which fizzles;
  - a single weave never matching a forbidden jutsu.
- [ ] A **library test** checks that every recipe in `data/jutsu/` is unique.
- [ ] No Node or scene-tree usage. All tests pass headless.

## Notes
