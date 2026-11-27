# Pixel Mages — Pitch & Pillars

Status: **LOCKED** (v0.1, 2026-11-27). Change only through `docs/decisions.md`.

## One-sentence pitch

> Survive waves of elemental critters in a single shifting arena by weaving runes into spells
> that react with your enemies and reshape the ground.

## Design approach

Mechanics first, then progression, then aesthetics:

1. **Core mechanics** (what the player does over and over): auto-cast, then weave, then react.
2. **Progression** (why they keep doing it): the rune draft within a run; hats and the Spellbook between runs.
3. **Aesthetics** (the mood): deferred until the grey-box prototype is fun.

We apply **subtractive design**: every feature must serve the pitch sentence, or it is cut.

## Genre

A survivors-like twin-stick roguelite. Basic attacks auto-cast. The skill layer is **weaving**:
gesturing runes with the sticks to build spells.

## Pillars

1. **Weaving is the game.** Every system feeds or rewards weaving.
2. **Low pressure, high ceiling.** Auto-cast keeps you alive; weaving makes you powerful.
3. **Systemic, not bespoke.** Spells come from a few rules combined, not hand-authored lists.
4. **One arena, ever-changing.** Spells change the ground; the battlefield is the level.
5. **Discovery.** Hidden Seals reward experimenting.

## The Three C's

- **Character:** a tiny, squat mage with a big floppy hat. Minimal animation set: idle, run,
  cast, weave, hurt, die. A physics bone on the hat supplies the expression.
- **Controls:** controller first.
  - Left stick: move.
  - RT: hold to single-weave with the right stick.
  - LT + RT: twin-weave.
  - LT alone: reserved (a dash, if playtests demand one).
- **Camera:** fixed angle that follows the player; no rotation, no zoom. This also keeps the
  pixel-art render stable.

## Scope cuts (v1 will NOT include)

- Story, dialogue, NPCs, towns
- Loot or inventory
- Camera control
- Procedural levels (one arena; maybe 3 later)
- Skill trees
- Multiplayer
- More than one nature per run
- Free-form gesture drawing (runes are cardinal flicks only)
