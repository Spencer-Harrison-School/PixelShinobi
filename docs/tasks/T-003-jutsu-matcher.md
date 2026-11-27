# T-003: Jutsu matcher + tests

- **Owner:** claude
- **Status:** review
- **Branch:** `claude/T-003-jutsu-matcher`
- **Depends on:** T-001, T-002, T-004

## Goal

Build the pure `JutsuMatcher`: a `WeaveResult` plus the carried jutsu (up to 4) gives the
matched `JutsuDef`, or a FIZZLE. See `docs/design/01-combat-and-magic.md` §5.

## May touch

- `game/core/weave/jutsu_matcher.gd`
- `game/tests/core/`

## Done when

- [x] Tests cover:
  - an exact match;
  - a wrong sequence, which fizzles;
  - an empty weave, which does nothing (no fizzle);
  - a recipe for a jutsu that isn't carried, which fizzles;
  - a twin weave matching a forbidden jutsu's two-hand recipe;
  - a twin weave that doesn't match, which fizzles;
  - a single weave never matching a forbidden jutsu.
- [x] A **library test** checks that every recipe in `data/jutsu/` is unique.
- [x] No Node or scene-tree usage. All tests pass headless.

## Notes

- 2026-11-27 (claude): `JutsuMatcher.match_weave(weave, carried)` returns a `Result` with an
  `Outcome` (NONE, MATCH, FIZZLE) and the matched `JutsuDef`. It's static and pure. A twin weave
  only considers forbidden jutsu, and a single weave only non-forbidden ones, so a twin weave
  never casts a normal jutsu. Prefixes and extra signs fizzle. The matcher doesn't enforce the
  4-jutsu carry limit; whoever builds the carried list does.
- `recipe_key()` identifies a full two-hand recipe. The library test uses it, and also checks
  that every recipe is non-empty, uses only cardinal signs, and that ids are unique.
- Tests: `tests/core/test_jutsu_matcher.gd` and `tests/core/test_jutsu_library.gd`. All 17
  tests pass headless. Branched from `claude/T-002-data-resources`, so merge T-002 first.
