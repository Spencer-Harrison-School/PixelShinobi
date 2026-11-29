# Combat & Magic

Status: **LOCKED v0.4 (2026-11-29).** Numbers are current tuning values from the data
resources, not final. v0.4 folds in decisions 35–41.

The combat loop: **strike to build chakra → spend it on a jutsu → weave a chakra word to
empower the next stretch → dash out → strike again.**

## 1. Controls (controller first)

| Input | Action |
|---|---|
| Left stick | Move |
| Right stick | Aim / melee direction (when not weaving) |
| X | Taijutsu **light** |
| Y | Taijutsu **heavy** (starts on press) |
| A | Dash (brief invulnerability; cancels attack recovery and a weave for free) |
| LB / RB | **Jutsu slot 1 / 2:** cast immediately, spending chakra |
| Hold RT | **Weave:** flick signs with the right stick, release RT to resolve a chakra word. Legs keep moving (at 78% speed); the weave plays on the upper body. |
| Hold LT + RT | **Twin weave:** both sticks weave, for the **empowered** chakra word. You are rooted, time slows, and damage breaks the weave. |

Keyboard and mouse (provisional):
- WASD: move. Mouse: aim. LMB: light. RMB: heavy. Space: dash.
- Q or 1 / E or 2: jutsu slots.
- Hold Shift and flick signs with the arrow keys; Ctrl + Shift for a twin weave, with IJKL as
  the left hand.

Strikes go in the character's facing, or along the right stick if it's held. Mouse aim steers
jutsu only.

## 2. Taijutsu

### Free chaining (decision 35)

- Light and heavy can be **freely alternated**; there are no fixed combo branches, finishers,
  rhythm windows or charge bonuses.
- Which move plays is chosen **deterministically** from the stance, the distance to the target
  and recent history (`TaijutsuSelector`). The left stick can pivot the next strike within the
  move's `pivot_degrees`.
- Presses during a move are buffered (0.3 s on Wind Step) so chains don't drop inputs.
- Styles trade physical properties (reach, travel, speed) but have **comparable damage and
  chakra throughput**.

### Stances (one per run; called styles in code)

| Stance | Inspiration | Moves now | State |
|---|---|---|---|
| **Wind Step** | Taekwondo | Light: mawashi geri R → mawashi geri L → 360° ushiro mawashi geri. Heavy: mae geri. All hand-authored sakuga kicks. | In game |
| **Gentle Palm** | Baguazhang | Opening palm → piercing palm → double pushing palm; heavy reuses the double palm at charged timing for now | In game |
| **Stone Fist** | — | Heavy hits, armour during swings | Planned |

Flowing Palm was renamed Gentle Palm (decision 37). The generated Wing Chun "Flowing Hands"
library was dropped (T-068).

### Feel rules (T-060 to T-065)

- **Snappy startup:** attacks jump straight into their anticipation pose with no blend.
  Offence keeps its startup and recovery, so it stays deliberate.
- **Defence breaks out of anything:** dash cancels attack recovery and weaves.
- **Hit stop** eases in and out on a curve, on the attacker's and target's local clocks only.
  One time-scale system (`TimeScaleChannel`) also drives twin-weave slow-mo and future
  slow-downs.
- **Enemy hit reactions** come in classes: stun < stagger < pop-up < knockdown < flyback. The
  class drives every feedback layer: flash, damage number, shake, rumble, VFX and sound
  (`CombatFeedbackProfile`).
- **Aim assist:** at move start the strike turns toward the best enemy in a 35° / 3 m cone, with
  limited magnetism (at most 0.25 m, only while the move itself steps). The strength is a player
  setting, and assist can be turned off.
- **Generous player hitboxes, precise enemy ones:** player boxes are scaled 1.2× and can have
  more than one per move; a sidestep out of a grunt's lane is a clean miss.

## 3. Chakra

- A **chakra bar** (100) that **recharges on its own**, slowly (3/s).
- **Chakra flow:** each taijutsu hit adds a flat amount (5). Repeated hits on the same target
  give less each time (×0.65, reset after 2 s).
- **No recharge or flow while weaving.**
- **Jutsu cost chakra** when cast. Signs and chakra words are free; a wrong weave fizzles for a
  small puff (2).
- There are no cooldowns or repeat penalties: chakra is the only limit.

## 4. Chakra natures

One nature per run, chosen at the start. A nature:
- **colors the whole shinobi** (every material slot, glow and eyes) and all jutsu effects;
- applies its **verbs** to every jutsu, and to strikes while Martial Infusion is active;
- decides which **chakra word** you can weave (§6).

| Nature | Color | Damage | Control | Ground effect | On hit |
|---|---|---|---|---|---|
| **Ember** (fire) | Orange-red | High, burns over time | Little | Fire patch | Spreads to nearby enemies |
| **Tide** (water) | Blue | Low | Knockback, slow | Puddle | Soaks the target |
| **Spark** (lightning) | **Violet** (decision in T-058) | Medium | Stun | Electrifies puddles | Chains to the next target |
| **Stone** (earth) | Earth tones | Slightly high | Heavy knockback | — | — |
| **Gale** (wind) | Pale green | Slightly low | Knockback | — | — |

Stone and Gale are playable (arena Tab cycles all five) but have only their damage and
knockback verbs and their chakra words so far.

Reactions (your nature against the enemy's element), not yet built:

| Combination | Reaction | Effect |
|---|---|---|
| Ember + Tide | Steam | A cloud that damages and blinds |
| Tide + Spark | Conduct | Chains through Soaked enemies and puddles |
| Ember + Spark | Burst | Explosion with knockback |

## 5. Jutsu

### Shape plus verbs

A **jutsu** defines a **shape** (what it physically does); the **nature** decides the verbs.
The verb rules are the same for every shape, and we hand-tune only the outliers
(`JutsuDef.nature_overrides`).

Jutsu sit in **static slots** and cast on a button press (decision 39). There are **2 active
slots for now** (LB / RB); the loadout can hold up to 4 (see `02-progression.md`).

| Jutsu | Cost | What it does | State |
|---|---|---|---|
| **Wall** | 30 | A barrier across your aim that blocks and punishes anything crossing it; nature verbs on contact | Slot 1 |
| **Martial Infusion** | 20 | Infuses your strikes with your nature's verbs (25% strength) for 8 s; recasting refreshes, it doesn't stack | Slot 2 |
| **Flash** | — | A blink-step shaped by the nature | Planned |
| ~~Bullet~~ | — | Retired in T-071 / T-072 | Removed |

Projectiles get separate collision volumes: generous against enemies (1.4×), small against the
world (0.5×) so they don't snag, and 1.0× against breakables.

## 6. Weaving and chakra words

- **Hold RT:** the hands snap together in a prayer clap. Each right-stick **flick** (past about
  80%, back below about 30%, snapped to the 4 cardinals) pulls the hands apart and snaps them
  into one of 4 seals (up, right, down, left), shown as a glyph near the hands with a note.
- **Release RT** to resolve the sequence against your nature's **chakra word**. A match
  activates the buff; anything else fizzles. Releasing with no signs does nothing.
- **Twin weave (LT + RT):** the right hand weaves the word's recipe and the left hand its twin
  recipe. A match activates the **empowered** tier (about 1.6× strength, 12 s instead of 8 s).
  You are rooted, time slows to 40%, and damage breaks the weave.
- A chakra word lasts about 8 s. A new word replaces the old one. Death or a nature change
  clears it.
- Jutsu cast while a word is active carry it (`JutsuCast.chakra_word`).

| Nature | Word | Recipe (twin) | Buff |
|---|---|---|---|
| Ember | Blaze Detonation 火遁・爆 | ↑ → ↑ (↓ ←) | Strikes detonate in a fiery area blast that burns |
| Tide | Abyssal Cleave 水遁・斬 | ← ↓ → (→ ↑) | Strikes send a water mass that stretches into a cleave; heals for 35% of damage dealt |
| Spark | Volt Velocity 雷遁・迅 | → ↑ → (← ↓) | +28% move speed, +25% attack speed; hits arc lightning to 2 more targets |
| Stone | Iron Bastion 土遁・磐 | ↓ ← ↓ (↑ →) | 35% damage reduction, poise armour, extra knockback |
| Gale | Rending Squall 風遁・裂 | ↑ ← ↓ (↓ →) | Strikes trigger a 4-hit gust that stacks bleed (up to 6) |

Chakra words are data (`data/chakra_words/*.tres`), one per nature for now. Recipes must be
unique within a nature.

**Open:** forbidden jutsu. In v0.3 the twin weave cast them; it now empowers chakra words.
Decision 38 still lets the loadout hold "hidden/forbidden" jutsu, but how they're cast is not
designed yet.

## 7. Enemies and rooms

- Enemies carry elements (for reactions). They come in melee, ranged and caster types, plus
  elites. Today: the **Grunt** (melee waves), the **Sparring Partner** (a rigged opponent for
  melee exchanges) and the **Heavy Dummy**.
- Each room locks until it's cleared (waves inside the room, `EncounterDirector`). Rooms are
  handcrafted and shuffled.
- **Telegraphs read at pixel scale** from the silhouette and a sound cue, not only from color.
  Enemy animation aims to be readable, the player's to be satisfying. Almost every player
  attack starts faster than an enemy attack, so wind-ups can be interrupted (T-063).

## 8. Implementation contract

- Natures, jutsu, chakra words, styles and moves, scrolls and enemies are **data resources**
  in `game/data/`.
- **The jutsu pipeline:** slot button → `PlayerController.cast_jutsu_slot()` → `ChakraBar.spend()`
  → `JutsuCast` (jutsu, rank, nature, aim, active chakra word) → `JutsuSpawner` → the shape
  scene, which applies the nature's verbs through `NatureVerbs`.
- **The weave pipeline:** `WeaveInput` → `WeaveResult` (right and left sign sequences) →
  `ChakraWordMatcher` (pure, tested) → `ChakraWordState` (the active buff and its timer) →
  `ChakraWordEffects` on hits.
- **`ChakraBar`** is a pure component (recharge, flow, diminishing, spend, fizzle, the weaving
  pause) with unit tests.
- **Taijutsu** is data-driven: a style is a set of moves (`TaijutsuStyle` → `TaijutsuMove`)
  with deterministic selection (`TaijutsuSelector`, `TaijutsuRouter`).
- **Player combat state is an explicit state machine:** move, dash, attack, weave, twin weave,
  hit-stun, dead.
- **Where to test:** the Shader Lab for any single system (Fluid Combat and Jutsu & Chakra Words
  modes), the arena for play with enemy waves (decision 41).
