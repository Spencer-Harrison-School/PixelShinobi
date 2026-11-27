# Task Board

One file per task: `T-###-slug.md`. Copy [`_TEMPLATE.md`](_TEMPLATE.md) to make a new one.
Agents update the status in both their task file and this table.

## Milestone 1: Grey-box brawl

Goal: one room, Tide only, a single enemy type in waves. The Shinobi Mage moves, dashes and
lands a taijutsu combo; kills drop chakra; signs ↑ and ↓ cast through the full grammar.
Placeholder animation is fine. Prove that **strike → harvest → weave** is fun.

Design: `docs/design/` v0.2 (decisions #15–22). Tasks below were re-scoped on 2026-11-27; each
affected task file has a "Scope change" note.

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-001 | [Install GUT + test runner](T-001-gut-setup.md) | codex | todo | none |
| T-002 | [Core data resources](T-002-data-resources.md) | claude | todo | none |
| T-003 | [Rune (sign) resolver + tests](T-003-rune-resolver.md) | claude | todo | T-001, T-002 |
| T-004 | [Weave input reader](T-004-weave-input.md) | codex | todo | T-002 |
| T-005 | [Grey-box room, camera, movement, aim + dash](T-005-arena-player.md) | codex | todo | none |
| T-006 | [Spell spawner + Bolt and Seal forms](T-006-spawner-forms.md) | claude | todo | T-003 |
| T-007 | [Grunt enemy + room encounter waves](T-007-slimes-waves.md) | codex | todo | T-005 |
| ~~T-008~~ | ~~Auto-cast + mana on the hat~~ (superseded by T-016, T-017) | n/a | dropped | |
| T-009 | [Render Phase 1: foundation](T-009-render-pipeline.md) | gemini | in-progress | none |
| T-010 | [Render Phase 2: artistic lighting](T-010-render-lighting.md) | gemini | todo | T-009 |
| T-011 | [Render Phase 3: environment lighting](T-011-render-environment.md) | gemini | todo | T-010 |
| T-012 | [Render Phase 4: edges, rim, specular](T-012-render-edges.md) | gemini | todo | T-010 |
| T-014 | Ninja-wizard model studies (on `codex/T-014-ninja-wizards`) | codex | done | none |
| T-015 | [Shinobi model cleanup + design refocus](T-015-shinobi-refocus.md) | claude | review | T-014 |
| T-016 | [Chakra gauge + wisps from fallen enemies](T-016-chakra.md) | codex | todo | T-002, T-007 |
| T-017 | [Taijutsu combo + player combat state machine](T-017-taijutsu.md) | claude | todo | T-002, T-005 |
| T-018 | [Rig + placeholder animations for the Shinobi Mage](T-018-shinobi-rig.md) | codex | todo | T-015 |
| T-019 | [Shinobi model in the render pipeline + palette swaps](T-019-shinobi-render.md) | gemini | todo | T-009, T-015 |

Can start in parallel now: T-001, T-002, T-005, T-018, plus Gemini's render track.

Render phases run alongside gameplay, in isolated test scenes. The render spec is
`docs/art/rendering-spec.md`.
