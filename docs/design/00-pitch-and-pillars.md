# Pixel Mages: Pitch & Pillars

Status: **LOCKED v0.5 (2026-11-30).** Change it only through `docs/decisions.md`.
v0.5 folds in decision 43 (the combat and magic redesign; see the decision log for the
history).

## One-sentence pitch

> A shinobi roguelite: fight with a martial style and a ninja tool to tag enemies with your
> chakra nature, weave hand signs to enhance yourself and empower your next jutsu, and spend
> chakra on big nature jutsu.

## Design approach

Mechanics first, then progression, then aesthetics, and **start small**. We apply subtractive
design: every feature serves the pitch sentence, or it is cut. How we build systems is in
[`docs/tech/systems-design-philosophy.md`](../tech/systems-design-philosophy.md).

## Genre

A dash-heavy, top-down action roguelite in the vein of Wizard of Legend and Hades, built from
our own systems:
- runs are floors of handcrafted combat rooms, each ending in a boss;
- the camera is our fixed orthographic 3D view (35–45° pitch), rendered as pixel art.

## Pillars

1. **Strike to fuel, spend to shape.** Taijutsu and your ninja tool are how you fight, and
   landing hits builds chakra; big nature jutsu on the shoulder buttons are how you spend it.
2. **Weaving is a skill, not a menu.** Hand signs woven under pressure form words: an
   **enhancement** that turns your hits into a tagging game, and **power words** that empower
   your next jutsu. Weaving costs time, not chakra.
3. **Your nature changes everything.** One chakra nature per run (Fire, Water or Lightning)
   decides your enhancement and your jutsu, and colors your shinobi.
4. **Three choices, one build.** Your style decides how you fight, your tool expands your
   moves, and your nature decides your magic. Shared rules join them: every hit tags the same
   way, whether it comes from a kick, a kunai or a jutsu.
5. **Feel first, read clearly.** Every input registers at once, every hit lands with layered
   feedback, and every enemy wind-up reads at pixel scale.

## The Three C's

- **Character:** the **Ronin Shinobi**. Hooded and masked, with layered robes, a coat and scarf
  on soft bone-chain cloth, shoulder armour, forearm and shin guards, and tabi. The runtime model is
  `game/actors/player/model/shinobi_mage.glb` (built from `art/characters/ronin_shinobi/`); its
  palette comes from the chakra nature. Animation is hand-authored (sakuga kicks, Baguazhang
  palms, ninja run, prayer-clap weaving, ninja tool moves); generated motion is for locomotion
  or in-betweens only. The run's ninja tool is visible on the character.
- **Controls:** controller first. The left stick moves and aims, Hades-style; the right stick
  is only for weaving and steering the wire. See `01-combat-and-magic.md` §1.
- **Camera:** fixed-angle orthographic follow camera; no rotation; pixel-snapped with
  sub-pixel compensation. Dynamic framing was tried and dropped (T-066).

## Scope cuts (v1 will NOT include)

- Story, dialogue, NPC towns (one hub at most: a training ground)
- Loot or inventory screens (finds are drafted picks)
- Camera control
- Procedural level *generation* (we shuffle handcrafted rooms)
- Multiplayer
- More than one nature, one stance or one ninja tool per run
- A free-form spell grammar (woven words are fixed recipes)
- More than 2 jutsu slots (one jutsu per nature for now)
- Weapon loot or swapping (the ninja tool is chosen at the start and kept all run)
- Cooldowns on jutsu (chakra is the only limit, until playtests say otherwise). Thrown tool
  ammo and the sword's twin spin recharge on timers; that is the tools' tradeoff, not a jutsu
  cooldown.

Skill trees were a scope cut in v0.3. Decision 38 brought back one narrow kind: each stance has
its own permanent passive and jutsu trees (see `02-progression.md`). Nothing else.
