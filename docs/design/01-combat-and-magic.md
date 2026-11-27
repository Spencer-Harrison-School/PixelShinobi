# Combat & Magic

Status: **LOCKED v0.3 (2026-11-27).** Numbers are starting values for tuning.

The combat loop: **strike to fill chakra → weave signs → cast a jutsu → dash out → strike again.**

## 1. Controls (controller first)

| Input | Action |
|---|---|
| Left stick | Move |
| Right stick | Aim (when not weaving) |
| X | Taijutsu **light** |
| Y | Taijutsu **heavy** (hold to charge) |
| A | Dash (brief invulnerability; cancels taijutsu recovery; cancels a weave for free) |
| Hold RT | **Weave:** flick signs with the right stick, then release RT to cast. You keep moving; aim locks to its last direction. |
| Hold LT + RT | **Twin weave** (forbidden jutsu only): both sticks weave. You are rooted, time slows to about 40%, and damage breaks the weave. |

Keyboard and mouse (provisional):
- WASD: move. Mouse: aim. LMB: light. RMB: heavy. Space: dash.
- Hold Shift and flick signs with the arrow keys; Ctrl + Shift for a twin weave, with IJKL as
  the left hand.

## 2. Taijutsu

### Combo tree (the same inputs for every style)

| Input | Result |
|---|---|
| X X X | Basic string, ending in the style's **finisher** |
| X X Y | **Launcher** or knockback branch |
| X Y | **Guard break** or stagger |
| Hold Y | Charged strike |
| Dash → X | Dash strike (gap closer) |

A dash cancels any recovery.

### Styles (one per run, chosen at the start; names are placeholders)

| Style | Pace | Identity | Reward for playing it well |
|---|---|---|---|
| **Stone Fist** | Slow | Heavy hits, armor during swings | You don't get interrupted; finishers stagger |
| **Wind Step** | Fast | Kicks that carry you forward | Mobility and the fastest chakra flow |
| **Flowing Palm** | Medium | Rhythm and sustain | Each hit has a rhythm window. A full string landed on rhythm makes the finisher heal and briefly boosts chakra flow. Getting hit breaks the rhythm. Healing per room is capped. |

Runs can find **techniques**: a new branch on the combo tree (a launcher, an air combo, a
counter).

## 3. Chakra

- A **chakra bar that recharges on its own**, slowly. Slow passive recharge is the floor.
- **Chakra flow:** taijutsu hits add a flat amount, and finishers add more. Repeated hits on
  the same target give less each time.
- **No recharge while weaving.**
- Each **jutsu costs chakra** when it's cast. Signs themselves are free.
- There are no cooldowns or repeat penalties: chakra is the only limit.

## 4. Chakra natures

One nature per run, chosen at the start. A nature:
- **colors the whole mage** (cloth, glow, eyes) and all jutsu effects;
- applies its **verbs** to every jutsu;
- flavors taijutsu **finishers** with its verb (the same verb rules at a smaller scale).

| Nature | Damage | Control | Ground effect | On hit |
|---|---|---|---|---|
| **Ember** | High, burns over time | Little | Fire patch | Spreads to nearby enemies |
| **Tide** | Low | Knockback, slow | Puddle | Soaks the target |
| **Spark** | Medium | Stun | Electrifies puddles | Chains to the next target |

Reactions (your nature against the enemy's element):

| Combination | Reaction | Effect |
|---|---|---|
| Ember + Tide | Steam | A cloud that damages and blinds |
| Tide + Spark | Conduct | Chains through Soaked enemies and puddles |
| Ember + Spark | Burst | Explosion with knockback |

Post-v1: Gale and Stone.

## 5. Jutsu

### Shape plus verbs

A **jutsu** defines a **shape** (what it physically does) and a fixed **hand-sign recipe**.
The **nature** decides the verbs. The verb rules are the same for every shape, and we
hand-tune only the outliers.

v1 shapes:

| Jutsu | Signs | Cost | Ember | Tide | Spark |
|---|---|---|---|---|---|
| **Bullet** (ranged) | ↑ → | Low | A fireball that bursts into a fire patch | A water jet: knockback, Soaks | A lightning bolt that chains |
| **Wall** (defense) | ↓ ↓ ← | Medium | A fire wall that burns anything crossing it | A wave wall that shoves enemies back | A fence that stuns on contact |
| **Flash** (mobility) | → → | Medium | A blink-step that leaves a burning trail | A slide that knocks enemies aside | A lightning step that strikes along its path |

### Weaving

- **Hold RT and flick the signs.** A flick is a deflection past about 80% and a return below
  about 30%, snapped to the 4 cardinals.
- Each sign shows as a glyph in a **trail near the hands** and plays a note.
- **Release RT to cast.** It casts if the sequence exactly matches a jutsu you carry and you
  have the chakra.
- **A wrong sequence fizzles:** a small chakra puff, not the full cost. A dash cancels the
  weave for free.
- Every jutsu's recipe is **fixed and unique across the whole library**, so recipes never
  collide.
- Known jutsu show on screen as a small scroll list with their signs.

### Forbidden jutsu (twin weave)

- Rare scrolls. **Hold both triggers**; each hand weaves its half of the recipe.
- You are rooted, time slows, and damage breaks the weave. The cost is high.
- v1 has **1** forbidden jutsu: a large area eruption, shaped by your nature.

## 6. Enemies and rooms

- Enemies carry elements (for reactions). They come in melee, ranged and caster types, plus
  elites.
- Each room locks until it's cleared (waves inside the room). Rooms are handcrafted and
  shuffled.
- Telegraphs read at pixel scale: wind-ups show in silhouette and color.

## 7. Implementation contract

- Natures, jutsu, styles, techniques, scrolls and enemies are **data resources**.
- **The jutsu pipeline:**
  `WeaveInput` → sign sequence → `JutsuMatcher` (pure) → `JutsuCast` → `JutsuSpawner`
  - the shape scene applies the nature's verbs.
- **`ChakraBar`** is a pure component (recharge, flow, spend, the weaving pause) with unit
  tests.
- **Taijutsu** is data-driven: a style is a combo tree of moves (`TaijutsuStyle` →
  `TaijutsuMove`).
- **Player combat state is an explicit state machine:** move, dash, attack (move id), weave,
  twin weave, hit-stun.
