# Task Board

One file per task: `T-###-slug.md`. Copy [`_TEMPLATE.md`](_TEMPLATE.md) to make a new one.
Agents update the status in both their task file and this table.

## Milestone 1: Grey box

Goal: one arena, Tide only, runes ↑ and ↓, the full grammar, slime enemies. No art.
Prove that weaving is fun.

| ID | Task | Owner | Status | Depends on |
|---|---|---|---|---|
| T-001 | [Install GUT + test runner](T-001-gut-setup.md) | codex | todo | none |
| T-002 | [Core data resources](T-002-data-resources.md) | claude | todo | none |
| T-003 | [Rune resolver + tests](T-003-rune-resolver.md) | claude | todo | T-001, T-002 |
| T-004 | [Weave input reader](T-004-weave-input.md) | codex | todo | T-002 |
| T-005 | [Grey-box arena + fixed camera + player movement](T-005-arena-player.md) | codex | todo | none |
| T-006 | [Spell spawner + Bolt and Sigil forms](T-006-spawner-forms.md) | claude | todo | T-003 |
| T-007 | [Slime enemy + wave director](T-007-slimes-waves.md) | codex | todo | T-005 |
| T-008 | [Auto-cast + mana on the hat](T-008-autocast-mana.md) | codex | todo | T-005, T-007 |
| T-009 | [Render Phase 1: foundation](T-009-render-pipeline.md) | gemini | in-progress | none |
| T-010 | [Render Phase 2: artistic lighting](T-010-render-lighting.md) | gemini | todo | T-009 |
| T-011 | [Render Phase 3: environment lighting](T-011-render-environment.md) | gemini | todo | T-010 |
| T-012 | [Render Phase 4: edges, rim, specular](T-012-render-edges.md) | gemini | todo | T-010 |

Tasks that can start in parallel right away: T-001, T-002, T-005 and T-009.

Render phases 1–4 run alongside gameplay, in isolated test scenes. Integrating them into the
arena is a separate task after M1. The render spec is `docs/art/rendering-spec.md`.
