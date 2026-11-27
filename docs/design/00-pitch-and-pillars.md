# Pixel Mages: Pitch & Pillars

Status: **LOCKED v0.3 (2026-11-27).** Change it only through `docs/decisions.md`.

## One-sentence pitch

> A shinobi mage roguelite: fight with a taijutsu style's combos, and weave hand signs to cast
> the jutsu you've learned from scrolls found along the way, shaped by your chakra nature.

## Design approach

Mechanics first, then progression, then aesthetics, and **start small**. We apply subtractive
design: every feature serves the pitch sentence, or it is cut.

## Genre

A dash-heavy, top-down action roguelite in the vein of Wizard of Legend, built from our own
systems:
- runs are floors of handcrafted combat rooms, each ending in a boss;
- the camera is our fixed 35° orthographic 3D view, rendered as pixel art.

## Pillars

1. **Strike to fuel, weave to spend.** Taijutsu combos are how you fight, and they speed up
   your chakra; jutsu are how you spend it.
2. **Jutsu are learned.** Every jutsu is a hand-sign recipe found on a scroll. Weaving it
   under pressure is the skill test.
3. **Your nature changes everything.** One chakra nature per run decides what every jutsu
   does, and colors your mage.
4. **Systemic, not bespoke.** Jutsu define shapes; natures define verbs. A new jutsu gets
   every nature's version almost for free.
5. **Start small, read clearly.** A few distinct pieces of content, each readable at pixel
   scale.

## The Three C's

- **Character:** the Shinobi Mage. Hooded and faceless, with glowing eyes, a trim-bordered
  poncho, a trailing scarf, gathered trousers and wrapped shins. The model is
  `game/actors/player/model/shinobi_mage.glb`; its whole palette comes from the chakra nature.
  The animation set (combo strings, dash, sign poses) is the biggest art cost.
- **Controls:** controller first, twin-stick. See `01-combat-and-magic.md` §1.
- **Camera:** fixed-angle orthographic follow camera; no rotation; pixel-snapped.

## Scope cuts (v1 will NOT include)

- Story, dialogue, NPC towns (one hub at most: a training ground)
- Loot or inventory screens (finds are drafted picks)
- Camera control
- Procedural level *generation* (we shuffle handcrafted rooms)
- Skill trees
- Multiplayer
- More than one nature or one taijutsu style per run
- A free-form spell grammar (jutsu are fixed recipes)
- Carrying more than 4 jutsu
- Weapons (taijutsu is unarmed)
- Cooldowns or cost penalties on jutsu (chakra is the only limit, until playtests say otherwise)
