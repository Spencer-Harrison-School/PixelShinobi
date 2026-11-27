# Pixel Mages: Pitch & Pillars

Status: **v0.2 (2026-11-27).** The direction is locked; details are drafts until the human
signs off. This replaces v0.1 (survivors-like with auto-cast); see `docs/decisions.md` #15–22.

## One-sentence pitch

> A fast, room-by-room roguelite brawler where you play a shinobi mage. You chain taijutsu
> strikes to harvest chakra from fallen enemies, then weave hand signs into elemental ninjutsu.

## Design approach

Mechanics first, then progression, then aesthetics:

1. **Core mechanics** (what the player does over and over): strike, kill, harvest chakra,
   weave, unleash ninjutsu, dash out.
2. **Progression** (why they keep doing it): signs, scrolls and techniques found during a run;
   natures, palettes and the Spellbook between runs.
3. **Aesthetics** (the mood): a hooded shinobi mage in 3D rendered as pixel art (see
   `docs/art/`).

We still apply **subtractive design**: every feature serves the pitch sentence, or it is cut.

## Genre

A dash-heavy, top-down action roguelite in the vein of Wizard of Legend, built from our own
systems:
- runs are floors made of handcrafted combat rooms, ending in a boss;
- the camera is our fixed 35° orthographic 3D view.

## Pillars

1. **Body and chakra.** Taijutsu (martial arts) is how you fight *and* how you earn magic.
   Chakra comes only from fallen enemies.
2. **Weaving is the payoff.** Hand signs turn harvested chakra into ninjutsu. Most of the skill
   ceiling lives here.
3. **Your nature is your style.** One chakra nature per run reshapes your strikes, your
   ninjutsu and your dash.
4. **Systemic, not bespoke.** Spells come from a few rules combined, not hand-authored lists.
5. **Fast and readable.** Dash, cancel and commit; every attack reads clearly at pixel scale.

## The Three C's

- **Character:** the Shinobi Mage. A hooded, faceless fighter with glowing eyes, a
  trim-bordered poncho, a trailing scarf, gathered trousers and wrapped shins. The model is
  `game/actors/player/model/shinobi_mage.glb`. The animation set (taijutsu, dash, sign poses)
  is the biggest art cost: budget for it.
- **Controls:** controller first, twin-stick. See `01-combat-and-magic.md`.
- **Camera:** fixed-angle orthographic follow camera; no rotation; pixel-snapped.

## Scope cuts (v1 will NOT include)

- Story, dialogue, NPC towns (one hub at most: a training ground)
- Loot or inventory screens (finds are drafted picks, not items to manage)
- Camera control
- Procedural level *generation* (we shuffle handcrafted rooms)
- Skill trees
- Multiplayer (Wizard of Legend has co-op; we cut it for v1)
- More than one nature per run (fusion natures are a post-v1 idea)
- Free-form gesture drawing (signs are cardinal flicks)
- Weapons (taijutsu is unarmed; any blades are ninjutsu forms, not equipment)
