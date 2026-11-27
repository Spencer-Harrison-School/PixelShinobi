# T-003: Rune (sign) resolver + tests

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-003-rune-resolver`
- **Depends on:** T-001, T-002

## Goal

Build the pure `RuneResolver`: `WeaveResult` + `Nature` + modifiers + seal techniques →
`SpellSpec`. It should implement the Form / Amplify / Graft grammar, Mirror (Resonance), seal
techniques, and the twin fallback from `docs/design/01-combat-and-magic.md` §5.

## May touch

- `game/core/weave/rune_resolver.gd`
- `game/tests/core/`

## Done when

- [ ] Tests cover:
  - a single sign;
  - amplify chains (↑↑, ↑↑↑);
  - grafts (↑↓, ↓↑);
  - mixed sequences (↑↑↓);
  - an empty weave;
  - the weave-length cap;
  - Mirror;
  - a `SealTechnique` match;
  - the twin fallback.
- [ ] All tests pass headless.
- [ ] No Node or scene-tree usage in the resolver.

## Notes
