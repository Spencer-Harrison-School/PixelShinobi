# T-003: Rune resolver + tests

- **Owner:** claude
- **Status:** todo
- **Branch:** `claude/T-003-rune-resolver`
- **Depends on:** T-001, T-002

## Goal

Build the pure `RuneResolver`: `WeaveResult` + `Nature` + modifiers + seals → `SpellSpec`. It
should implement the Form / Amplify / Graft grammar, Mirror (Resonance), Seals, and the twin
fallback from `docs/design/01-magic-system.md`.

## May touch

- `game/core/weave/rune_resolver.gd`
- `game/tests/core/`

## Done when

- [ ] Tests cover:
  - a single rune;
  - amplify chains (↑↑, ↑↑↑);
  - grafts (↑↓, ↓↑);
  - mixed sequences (↑↑↓);
  - an empty weave;
  - the weave-length cap;
  - Mirror;
  - a Seal match;
  - the twin fallback.
- [ ] All tests pass headless.
- [ ] No Node or scene-tree usage in the resolver.

## Notes

- **Scope change (2026-11-27, design v0.2):** the twin-weave seal type is `SealTechnique`. The grammar is otherwise unchanged.
