# Pixel Mages: Pitch & Pillars

Status: **LOCKED v0.4 (2026-11-29).** Change it only through `docs/decisions.md`.
v0.4 folds in decisions 35–41 (see the decision log for the history).

## One-sentence pitch

> A shinobi roguelite: fight with a martial stance's strikes to build chakra, spend it on the
> jutsu in your loadout, and weave hand signs into chakra words that empower you, all shaped by
> your chakra nature.

## Design approach

Mechanics first, then progression, then aesthetics, and **start small**. We apply subtractive
design: every feature serves the pitch sentence, or it is cut. How we build systems is in
[`docs/tech/systems-design-philosophy.md`](../tech/systems-design-philosophy.md).

## Genre

A dash-heavy, top-down action roguelite in the vein of Wizard of Legend, built from our own
systems:
- runs are floors of handcrafted combat rooms, each ending in a boss;
- the camera is our fixed orthographic 3D view (35–45° pitch), rendered as pixel art.

## Pillars

1. **Strike to fuel, spend to shape.** Taijutsu is how you fight, and landing strikes builds
   chakra; jutsu on the shoulder buttons are how you spend it.
2. **Weaving is a skill, not a menu.** Hand signs woven under pressure form a **chakra word**:
   a timed buff on your strikes and jutsu. Weaving both hands empowers it, at a risk.
3. **Your nature changes everything.** One chakra nature per run decides what your jutsu,
   strikes and chakra word do, and colors your shinobi.
4. **Systemic, not bespoke.** Jutsu define shapes; natures define verbs. A new jutsu gets
   every nature's version almost for free.
5. **Feel first, read clearly.** Every input registers at once, every hit lands with layered
   feedback, and every enemy wind-up reads at pixel scale.

## The Three C's

- **Character:** the **Ronin Shinobi**. Hooded and masked, with layered robes, a coat and scarf
  on soft bone-chain cloth, shoulder armour, forearm and shin guards, and tabi. The runtime model is
  `game/actors/player/model/shinobi_mage.glb` (built from `art/characters/ronin_shinobi/`); its
  palette comes from the chakra nature. Animation is hand-authored (sakuga kicks, Baguazhang
  palms, ninja run, prayer-clap weaving); generated motion is for locomotion or in-betweens
  only.
- **Controls:** controller first, twin-stick. See `01-combat-and-magic.md` §1.
- **Camera:** fixed-angle orthographic follow camera; no rotation; pixel-snapped with
  sub-pixel compensation. Dynamic framing was tried and dropped (T-066).

## Scope cuts (v1 will NOT include)

- Story, dialogue, NPC towns (one hub at most: a training ground)
- Loot or inventory screens (finds are drafted picks)
- Camera control
- Procedural level *generation* (we shuffle handcrafted rooms)
- Multiplayer
- More than one nature or one stance per run
- A free-form spell grammar (jutsu and chakra words are fixed recipes)
- Carrying more than 4 jutsu (2 active slots for now)
- Weapons (taijutsu is unarmed)
- Cooldowns on jutsu (chakra is the only limit, until playtests say otherwise)

Skill trees were a scope cut in v0.3. Decision 38 brought back one narrow kind: each stance has
its own permanent passive and jutsu trees (see `02-progression.md`). Nothing else.
