# Combat & Magic

Status: **v0.2 draft (2026-11-27).** This replaces `01-magic-system.md` (v0.1). The sign
grammar carries over; auto-cast is gone. Numbers are starting values for tuning.

The combat loop, every few seconds:

**Strike → Kill → Harvest chakra → Weave → Ninjutsu**, dashing in and out throughout.

## 1. Controls (controller first)

| Input | Action |
|---|---|
| Left stick | Move |
| Right stick | Aim (when not weaving) |
| X | Taijutsu: a 3-hit combo string |
| A | Dash (brief invulnerability; cancels taijutsu recovery) |
| Hold RT | Single weave: flick signs with the right stick, release RT to cast. You keep moving; aim locks to its last direction. |
| Hold LT + RT | Twin weave: both sticks weave. You are rooted, time slows to about 40%, and damage breaks the weave. |
| Y | Reserved (a signature technique, if playtests want one) |

Keyboard and mouse (provisional):
- WASD: move. Mouse: aim. LMB: taijutsu. Space: dash.
- Hold RMB and flick signs with the arrow keys; Shift + RMB for a twin weave, with IJKL as the
  left hand.

## 2. Taijutsu (basic combat)

- A **3-hit combo**: jab, jab, then a **finisher**. Each hit lunges a short distance toward the
  aim direction.
- The finisher applies your **nature's mark** and a nature effect (see §4).
- A dash cancels any taijutsu recovery. Taijutsu can follow a dash immediately (dash strike).
- Taijutsu costs nothing. It always works, so you never run dry and stall.
- Upgrades found during a run add **techniques**: new finishers, a charged strike, a launcher.

## 3. Chakra (mana)

- **Chakra comes only from fallen enemies.** It does not regenerate on its own.
- Each enemy releases **chakra wisps** on death, by tier: small 1, elite 3, mini-boss 6.
  The wisps are pulled toward you within a radius.
- **Taijutsu kills release +1 wisp.** This pays you for fighting up close.
- **The chakra gauge holds pips.** It starts at 6 and is shown on the character: the poncho's
  trim lozenges light up (fallback: a ring at the feet). Each sign costs 1 pip. A twin weave
  needs a full gauge.
- Chakra left over is kept between rooms in a floor.

## 4. Natures

One per run, chosen at the start. A nature changes every layer of combat:

| Nature | Identity | Mark | Taijutsu finisher | Dash | Ground effect |
|---|---|---|---|---|---|
| **Ember** | Aggression | Burning (spreads on death) | Flame palm: a short cone | Leaves a fire trail | Fire patches |
| **Tide** | Control | Soaked (slowed) | Wave kick: knockback | Slips through enemies | Puddles |
| **Spark** | Speed | Charged | Lightning jab: chains to 2 | Shorter cooldown | Electrifies water and wet enemies |

Post-v1: **Gale** and **Stone**, and **fusion natures** (two natures combined, unlocked
mid-run).

### Reactions (your nature against the enemy's element)

| Combination | Reaction | Effect |
|---|---|---|
| Ember + Tide | Steam | A cloud that damages and blinds |
| Tide + Spark | Conduct | Chains through Soaked enemies and puddles |
| Ember + Spark | Burst | Explosion with knockback |

## 5. Signs (ninjutsu input)

A **sign** is one flick of the stick: past about 80% deflection, then back below about 30%,
snapped to the 4 cardinals. Each sign shows as a glyph near the hands and plays a note.

| Sign | Form | What it does |
|---|---|---|
| ↑ | **Bolt** | A projectile along the aim direction |
| ↓ | **Seal** | A ground zone at your feet or the aim point |
| ← | **Ward** | Orbits or shields around you |
| → | **Call** | A summon or clone that fights for a while |

### Grammar (unchanged from v0.1)

1. **The first sign is the Form.**
2. **Repeating the previous sign Amplifies it**: ↑↑ fires 3 bolts; ↑↑↑ fires 5 larger bolts.
3. **A different sign Grafts** its form onto the previous form's hook:
   - ↑↓: a bolt that leaves a seal where it lands.
   - ↓↑: a seal that fires bolts.
   - ←↑: orbiting shards that launch outward.
   - →←: a warded summon.

The weave length is capped: it starts at 2 and can be upgraded to 4.

### Twin weave

The left and right hands each weave a sequence, and both resolve together as one spell:
- **Mirror** (the same sequence on both hands) gives **Resonance**: the spell is cast doubled
  and stronger.
- **A specific asymmetric pair** gives a **Seal technique**: a named, hidden ninjutsu unique
  to each nature.
  - Example: Tide with Left ↓↓ and Right ↑↑ is **Geyser**.
- Discovering a seal technique records it in the **Spellbook**.

## 6. Enemies and rooms

- Enemies carry elements. They come in melee, ranged and caster types, plus elites.
- Each room locks until it's cleared (waves inside a room). Rooms are handcrafted and shuffled.
- Telegraphs are readable at pixel scale: wind-ups must show in silhouette and color.

## 7. Implementation contract

- Taijutsu, signs, natures, techniques, seal techniques and enemies are **data resources**.
- The weave pipeline stays separate and testable:
  `WeaveInput` → sign sequence → `RuneResolver` → `SpellSpec` → `SpellSpawner`.
  The resolver is pure logic.
- `ChakraGauge` is a pure component (gain, spend, cap, full check) with unit tests.
- Combat state (combo step, dash, weave, hit-stun) is an explicit state machine on the player.
