# Magic System & Weaving

Status: **LOCKED** (v0.1, 2026-11-27). Numbers are starting values and are expected to change
during tuning.

Your **Nature** decides *what* your magic is. Your **Runes** decide *how* it behaves.

## 1. Natures

You pick one nature per run, through your hat. A nature defines:
- your auto-cast;
- the mark your spells apply;
- the ground effect;
- a trait;
- how every rune form behaves.

| Nature | Identity | Mark | Ground effect | Trait |
|---|---|---|---|---|
| Ember | Aggression, damage over time | Burning (spreads on death) | Fire patches | Burning enemies drop extra mana |
| Tide | Control, space | Soaked (slow) | Puddles | Spells push enemies |
| Spark | Speed, chains | Charged | None; electrifies existing effects | Every 3rd rune is free |

Names are placeholders until the aesthetics pass.

### Reactions (your nature against the enemy's element)

Enemies carry elements. The enemy mix per run creates the reactions:

| Combination | Reaction | Effect |
|---|---|---|
| Ember + Tide | Steam | Cloud that damages and blinds |
| Tide + Spark | Conduct | Chains through Soaked enemies and puddles |
| Ember + Spark | Burst | Explosion with knockback |

## 2. Auto-cast

- Fires automatically at the nearest enemy, flavored by your nature.
- **Hits generate mana.** This ties the passive layer to the active one.

## 3. Mana

- Your hat holds **mana pips**, displayed on the hat itself. Start: 6.
- Each rune costs 1 pip.
- A twin weave requires a full hat.

## 4. Runes

A rune is one **flick**: the stick passes about 80% deflection, then returns below about 30%.
Directions snap to the 4 cardinals.

| Rune | Name | Form |
|---|---|---|
| ↑ | Bolt | Projectile along your movement heading, with light aim assist toward the nearest group |
| ↓ | Sigil | Ground zone under you or just ahead of you |
| ← | Ward | Orbits or shields around you |
| → | Call | A familiar or totem that auto-casts for a duration |

Feedback for each rune:
- a glowing glyph in a ring around the hat;
- a musical note per direction, so a weave plays a melody.

## 5. Grammar (single weave)

To cast: **hold RT**, flick runes with the right stick, then **release RT**. You keep full
movement. A single weave cannot be interrupted.

1. **The first rune is the Form.**
2. **Repeating the previous rune Amplifies it** (count, size or duration).
   - ↑↑ gives 3 bolts.
   - ↑↑↑ gives 5 larger bolts.
3. **A different rune Grafts** its form onto the previous one's on-hit, on-end or on-tick hook.
   - ↑↓: a bolt that leaves a sigil where it lands.
   - ↓↑: a sigil that fires bolts at enemies inside it.
   - ←↑: orbiting shards that launch outward when they expire.
   - →←: a familiar with a ward.

Weave length is capped (starts at 2, upgradeable to 4). Releasing with no runes does nothing.

## 6. Twin weave

To cast: **hold LT + RT**. Both sticks weave.
- You are rooted in place.
- Time slows to about 40%.
- Taking damage breaks the weave.
- It requires a full hat.

The left and right sequences resolve as one spell:
- **Mirror** (identical sequences on both hands) = **Resonance**: the spell is cast doubled and
  empowered.
- **A specific asymmetric pair** = a **Seal**: a named, hidden spell unique to that nature.
  - Example: Tide with Left ↓↓ and Right ↑↑ = **Geyser** (floods the screen, launches enemies).
- Discovering a seal records it in the persistent **Spellbook**.
- Anything else resolves as the right-hand spell, amplified once.

## 7. Implementation contract

- Every form is one component with hooks: `on_hit`, `on_end`, `on_tick`.
- Natures, runes, modifiers, seals and enemies are **data resources**, not code.
  - Adding content must never require editing core systems.
- The weave input reader is separate from spell resolution:
  - the input produces a rune sequence;
  - the resolver turns sequence + nature + modifiers into a spell description;
  - the spawner builds it.
  - Each stage must be testable without the others.

## 8. Keyboard and mouse (provisional)

- Move: WASD.
- Single weave: hold RMB, then flick runes with the arrow keys.
- Twin weave: hold Shift + RMB; IJKL for the left hand, arrow keys for the right.

To be revisited after controller playtests.
