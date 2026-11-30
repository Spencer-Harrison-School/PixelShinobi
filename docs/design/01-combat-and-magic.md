# Combat & Magic

Status: **v0.5 (2026-11-30), approved by the human in conversation (decision 43).** This is the
target design. The build on `main` still runs v0.4 until the v0.5 tasks land; §10 lists what
changes in code. Numbers are starting tuning values, not final.

The combat loop: **fight with your style and tool to tag enemies → weave to prepare your nature's
enhancement and power words → spend chakra on a big nature jutsu → dash out → keep the tags
going.**

Three choices make a run, all fixed at the start: **style** (how you fight), **ninja tool** (what
it adds to your moves) and **nature** (your magic).

### What changed from v0.4

- The right stick no longer aims. The **left stick** moves and sets the attack direction, as in
  Hades.
- **Heavy attacks are gone.** Y and B belong to your **ninja tool**.
- **Twin weave is gone.** LT steers the giant shuriken's wire.
- Natures are called **Fire, Water and Lightning** (code: Ember, Tide, Spark).
- Weaving makes an **enhancement** (a 30 s mode that tags enemies) and **power words** (stored
  modifiers for your next jutsu). The old chakra words are retired.
- Jutsu are **nature-specific spenders**, one per nature for now. Wall, Martial Infusion and the
  "shape plus verbs" rule are retired.

## 1. Controls (controller first)

| Input | Action |
|---|---|
| Left stick | Move, and the direction of attacks and throws |
| X | Taijutsu **light** (your style's chain) |
| Y | **Tool link:** your tool's melee follow-up |
| B | **Tool throw** (sword: **twin spin**) |
| A | Dash (brief invulnerability; cancels attack recovery and a weave) |
| LB / RB | **Jutsu slots:** cast immediately, spending chakra |
| Hold RT + right stick | **Weave:** flick signs, release RT to resolve a word |
| Hold LT + right stick | **Wire:** steer the giant shuriken while it's in flight |

- Facing is kept when the left stick is released.
- **An attack's direction commits when it starts.** The next attack can redirect.
- Aim assist (§2) turns strikes and throws toward the best target, so moving toward an enemy and
  pressing attack is reliable.
- The right stick does nothing on its own. It is only read while RT or LT is held, which keeps it
  free for later special inputs.
- LT does nothing for kunai, shuriken or sword yet.

Keyboard and mouse: **to be remapped for v0.5** (open, §11).

## 2. Taijutsu

### The light chain

- Each style has a **3-move light chain**. Each X press plays the next move.
- **Tool moves keep your place in the chain:** X → Y → X resumes at light 2, and X → B → X does
  too.
- **The dash does not reset the chain.** Dash, then X continues it.
- The chain resets after **about 0.8 s with no attack input**, or after light 3.
- Presses during a move are buffered (0.3 s on Wind Step) so chains don't drop inputs.
- Styles trade physical properties (reach, travel, speed) but have **comparable damage and
  chakra throughput**.

This replaces v0.4's free light/heavy alternation (decision 35). The chain is now a fixed
sequence, and tool moves are where you choose.

### Styles (one per run)

| Style | Inspiration | Light chain | State |
|---|---|---|---|
| **Wind Step** | Taekwondo | Mawashi geri R → mawashi geri L → 360° ushiro mawashi geri (hand-authored sakuga kicks) | In game |
| **Gentle Palm** | Baguazhang | Opening palm → piercing palm → double pushing palm | In game |
| **Stone Fist** | — | Heavy hits, armour during swings | Planned |

Wind Step's mae geri heavy and Gentle Palm's charged double palm leave the player's move set.

### Feel rules (kept from v0.4)

- **Snappy startup:** attacks jump straight into their anticipation pose with no blend. Offence
  keeps its startup and recovery, so it stays deliberate.
- **Defence breaks out of anything:** the dash cancels attack recovery, weaves and channelled
  jutsu.
- **Hit stop** eases in and out on a curve, on the attacker's and target's local clocks only
  (`TimeScaleChannel`).
- **Enemy hit reactions** come in classes: stun < stagger < pop-up < knockdown < flyback. The
  class drives every feedback layer (`CombatFeedbackProfile`).
- **Aim assist:** at move start the strike or throw turns toward the best enemy in a 35° / 3 m
  cone, with limited magnetism (at most 0.25 m, only while the move itself steps). The strength
  is a player setting, and assist can be turned off.
- **Generous player hitboxes, precise enemy ones:** player boxes are scaled 1.2×; a sidestep out
  of a grunt's lane is a clean miss.

## 3. Ninja tools

One tool per run, chosen at the start with your style and nature.
- Each tool has **one fixed move set** that links from any style's chain.
- The tool is **visible on the character**, so the build reads at a glance.
- Tool hits are **direct hits**, the same as taijutsu: they build chakra and apply enhancement
  stacks (§5).

| Tool | Identity | Y (link) | B | Ammo |
|---|---|---|---|---|
| **Kunai** | Close pressure, precise throws | A stronger melee follow-up | Throw a kunai | 3 |
| **Shuriken** | Fast ranged spam | Quick close slash | Rapid throw | 6–8 |
| **Sword** | Reach and committed melee; dual-wield main blade + tanto | Main-blade strike: reach, commitment | **Twin spin** | 1 spin charge |
| **Giant shuriken** | Broad sweeps, slow ranged crowd control | Wide melee sweep (AoE) | Slow ranged AoE throw, wire-steerable | 1 |

### Ammo: pick up or wait

- Each thrown item has **its own recharge timer, started when it's thrown**. Picking it up skips
  the rest of the timer, so you can go deal with other enemies without much penalty.
- Starting timers: **kunai 3–4 s each, shuriken 1.5–2 s each.**
- **Stuck in an enemy:** hitting that enemy returns it. If the enemy dies, it returns at once.
- **On the floor:** walk over it to pick it up, with a small pull radius.
- **Future:** a small mark over enemies with an item stuck in them, so "hit them to get it back"
  reads.
- Ranged hits build stacks exactly like melee. Ammo and recharge are the tradeoff for that fast,
  safe stack building.

### Sword: twin spin (B)

The sword has no throw.
- B is a sweeping, spinning slash with both blades. It **travels half the dash distance** and
  deals **circular AoE over its duration**.
- It is **invulnerable only while spinning**, not during startup or recovery. The dash cancels
  its recovery.
- **One charge, recharging over 2.5–3 s**, on the same recharge system as thrown ammo. It's a
  burst move, not a second dash.

### Giant shuriken: the wire (LT)

- After a B throw, **hold LT and use the right stick to steer** the giant shuriken. Steering bends
  its path with some inertia, like pulling a thrown object on a wire.
- The left stick still moves you.
- It flies until it hits a wall, loses momentum, or reaches **6 s**.
- **Releasing LT drops the wire** and the shuriken comes back to you. Your right thumb is never
  locked out of the face buttons longer than you choose.
- It comes back on its own after its flight. If it stops against a wall, walk over to it or wait
  for its recharge.
- The regular shuriken has **no wire**.

## 4. Chakra

- A **chakra bar** (100) that **recharges on its own**, slowly (3/s).
- **Chakra flow:** each direct hit adds a flat amount (5). Repeated hits on the same target give
  less each time (×0.65, reset after 2 s).
- **No recharge or flow while weaving.**
- **Only jutsu cost chakra.** Weaving costs time, not chakra.
- There are no cooldowns or repeat penalties on jutsu: chakra is the only limit (decision 29).

## 5. Natures and enhancements

One nature per run, chosen at the start. A nature:
- **colors the whole shinobi** (every material slot, glow and eyes) and its effects;
- decides your **enhancement** (this section) and your **jutsu** (§7).

| Nature | Code name | Color | Enhancement | Jutsu |
|---|---|---|---|---|
| **Fire** | Ember | Orange-red | Combustion | Furnace Breath |
| **Water** | Tide | Blue | Chakra Flow | Water Prison |
| **Lightning** | Spark | Violet | Overcharge | Storm Rush |

Earth and Wind (Stone, Gale) have no enhancement or jutsu in v0.5 (§11).

### Shared stack rules

The enhancement is the **taijutsu minigame**: tag enemies, keep the tags going and cash them out.

- While your enhancement is active, every hit except after-effects (§6) gives the target **+1
  of your nature's stack**. That covers taijutsu, tool links, throws and jutsu.
- Stacks go **1 → 2 → 3**. **At 3, the target's stacks are used up** and the nature's payoff
  happens.
- **Stacks drop off** after about **4 s** with no new stack on that enemy. Keeping tags alive is
  part of the play.
- When the enhancement ends, no new stacks are applied. Stacks already on enemies keep their
  own timers.
- **Display:** up to 3 pips in the nature color above each tagged enemy.

### Fire: Combustion

Explosive chain pressure. Spread tags across a group and keep it exploding.

- Hits apply **Burning**.
- **Every stack gain triggers an explosion on that enemy:** small at 1, small at 2, **large and
  higher-damage at 3**, which uses up its stacks.
- **Spread rule:** when you hit any enemy, that enemy gets +1 (its normal +1 only), and **every
  other Burning enemy also gets +1**.
- The spread counts **every hit**, gated to at most **one spread per 0.5 s** to start.
- Explosions are after-effects: they add no stacks and trigger no spread.

### Water: Chakra Flow

Fluid pressure and resource generation. Tag widely to fuel frequent jutsu.

- Hits apply **Saturated**.
- **Every hit grants bonus chakra** scaled by how many enemies are Saturated right now.
- **At 3:** light single-target water damage and a **large chakra burst**, using up its stacks.

### Lightning: Overcharge

Speed and precision. Keep momentum, then cash out for stuns.

- Hits apply **Charged**.
- Each Charged enemy grants you **bonus movement speed (capped)** and **bonus attack speed (not
  capped)**.
- **At 3:** lightning damage and a **stun** on that enemy, using up its stacks.
- The tension: keep many enemies tagged for speed, or focus targets to cash out stuns.
- **Watch:** uncapped attack speed speeds up hand-authored sakuga animation, hit stop and input
  buffering. A playback-rate limit may sit under the stat.

## 6. Hit classes

| Class | Sources | Adds stacks and triggers enhancement effects | Chakra flow |
|---|---|---|---|
| **Direct** | Taijutsu, tool links, throws, twin spin | Yes | Yes |
| **Jutsu** | Jutsu hits | Yes | Open (§11) |
| **After-effect** | Explosions, damage ticks, aftershocks, chains | No | No |

After-effects deal damage only and never trigger anything. They are what stop the enhancement
rules from looping.

The full rules are in the combat model spec,
[`docs/tech/combat-model.md`](../tech/combat-model.md):
- enemy states;
- the order a hit resolves in;
- crowd control and resistance;
- stacks;
- player attack states.

## 7. Jutsu

- Jutsu are **big, nature-specific spenders**: the nature fantasy, with damage plus utility.
- They cast on a slot button (LB / RB) and cost chakra. There is **one jutsu per nature for
  now**.
- **Jutsu hits apply stacks like any other hit** (§6). Jutsu never use up stacks.
- **Casting uses up both stored power words** (§8) and applies them to the jutsu.
- The dash cancels a channelled jutsu and ends it.

### Fire: Furnace Breath

- A **continuous flame stream for 3 s** from the front of your character.
- **You keep walking** with the left stick. The stream follows your facing with a **slowed turn
  rate**, so you can't spin 360° and break the stream's flow.
- Hits are very frequent, so enemies in the stream are **stunlocked**, and its total damage is
  **high**.
- With Combustion, each tick is a hit, and the 0.5 s spread gate paces the cascade.

### Water: Water Prison

- Traps enemies in **levitating spheres of water** for **3 s**.
- Trapped enemies are **stunned** and take **continuous ticking damage**.
- The prison sets up taijutsu: a group of helpless targets to tag.

### Lightning: Storm Rush

- You become lightning and **zip from enemy to enemy** (up to about 6), striking each one.
- You're **invulnerable** during the rush and end where the last enemy was.
- Each contact hit is **low damage**. After each enemy is hit, an **aftershock** of lightning
  **stuns it for 3 s**.
- The rush leaves you beside stunned enemies, ready to tag them for Overcharge.

Retired from v0.4:
- **Wall and Martial Infusion.** Chakra words, and now enhancements, cover strike buffs.
- **"Shape plus verbs" as a design rule.** `NatureVerbs` can stay as shared code underneath.

## 8. Weaving

### Input (kept from v0.4)

- **Hold RT:** the hands snap together in a prayer clap. Each right-stick **flick** (past about
  80%, back below about 30%, snapped to the 4 cardinals) snaps the hands into one of 4 seals,
  shown as a glyph near the hands.
- **Release RT** to resolve the sequence against the words you know. A match takes effect;
  anything else fizzles. Releasing with no signs does nothing.
- Legs keep moving (at 78% speed); the weave plays on the upper body.
- **Weaving costs no chakra, only time.**

### Word slots

You hold **3 words**: **1 enhancement + 2 power words.**

- **Enhancement word (one per nature):** turns on your enhancement for **30 s**. Weaving it again
  refreshes the timer.
- **Power words:** stored until your next jutsu, which **uses up both at once**. You can keep
  your enhancement running and still spend two power words on a jutsu.
- With both power slots full, a new power word replaces the oldest.
- The same power word twice stacks to double strength (provisional).
- Death or a nature change clears all words.

### Power words (start simple)

These are the same for every nature to start.

| Word | Effect on the next jutsu |
|---|---|
| **Might** (placeholder) | Increased damage |
| **Reach** (placeholder) | Increased range: radius, width or length, whichever the jutsu has |

### Recipes (provisional)

The enhancement words keep each nature's current chakra-word recipe. Power-word recipes must not
collide with any of them.

| Word | Recipe |
|---|---|
| Combustion (Fire) | ↑ → ↑ |
| Chakra Flow (Water) | ← ↓ → |
| Overcharge (Lightning) | → ↑ → |
| Might | ↓ ↓ ↑ |
| Reach | ← → ← |

## 9. Enemies and rooms

- Enemies carry elements (for reactions). They come in melee, ranged and caster types, plus
  elites. Today: the **Grunt** (melee waves), the **Sparring Partner** (a rigged opponent for
  melee exchanges) and the **Heavy Dummy**.
- Each room locks until it's cleared (waves inside the room, `EncounterDirector`). Rooms are
  handcrafted and shuffled.
- **Telegraphs read at pixel scale** from the silhouette and a sound cue, not only from color.
  Almost every player attack starts faster than an enemy attack, so wind-ups can be interrupted
  (T-063).
- Three jutsu with 3 s stuns, plus Overcharge stuns, mean elites and bosses need
  **crowd-control resistance** (§11).
- Nature reactions (Fire + Water = Steam, Water + Lightning = Conduct, Fire + Lightning =
  Burst) are unchanged from v0.4 and still not built.

## 10. Implementation contract

### Kept

- Natures, jutsu, words, styles and moves, tools, scrolls and enemies are **data resources** in
  `game/data/`.
- **`ChakraBar`** stays a pure component with unit tests.
- **Taijutsu** stays data-driven (`TaijutsuStyle` → `TaijutsuMove`).
- The weave input (`WeaveInput` → `WeaveResult` → `ChakraWordMatcher`) stays. It only reads the
  right hand now.
- **Where to test:** the Shader Lab for any single system, the arena for play with enemy waves
  (decision 41).

### Changes from the v0.4 code

- **Input:** attack direction comes from the left stick and facing. Right-stick aim and the
  heavy input are removed. Y, B and LT are rebound.
- **Taijutsu:**
  - The chain position is tracked explicitly (advance on X, held through tool moves and the
    dash, reset by the idle timer).
  - Heavy moves come out of the style data.
  - `TaijutsuSelector` picks the move by chain position.
- **Ninja tools (new):**
  - A `NinjaToolDef` resource per tool: link move, B action, ammo count, recharge.
  - A pure, tested **ammo component**: per-item recharge timers, pickup and return on hit or
    death. It also runs the twin spin's charge.
  - Projectiles get the existing projectile collision volumes.
- **Word state:** `ChakraWordState` becomes the three-slot store:
  - an enhancement with a 30 s timer;
  - two power words, used up by a cast.
- **Twin weave removed:**
  - the state-machine state and the LT + RT input;
  - the empowered tier.

  `TimeScaleChannel` stays for hit stop.
- **Enhancement stacks (new):**
  - A pure, tested per-enemy **stack component**: count, decay timer, the payoff at 3.
  - Per-nature payoff and rule data: Fire's spread and gate, Water's chakra scaling, Lightning's
    speed bonuses and cap.
- **Hits** carry a **hit class** (direct, jutsu, after-effect), and enhancement code checks it.
- **Jutsu pipeline:**
  - slot button → `ChakraBar.spend()` → `JutsuCast` (jutsu, nature, aim, the power words used up)
    → `JutsuSpawner` → the jutsu scene.
  - New scenes: Furnace Breath, Water Prison, Storm Rush.
  - Wall and Martial Infusion leave the loadout.
- **Player state machine:**
  - States: move, dash, attack (light, tool link, throw, twin spin), weave, channelled jutsu,
    hit-stun, dead.
  - Twin weave is removed.
- **Names:** design docs say Fire, Water and Lightning. Whether code renames Ember, Tide and
  Spark is a task decision.

## 11. Open

- **Combat model:** drafted in [`docs/tech/combat-model.md`](../tech/combat-model.md) (T-079).
  Its proposed rules are waiting for sign-off. They cover:
  - trapped enemies being hittable;
  - no base chakra flow on jutsu hits;
  - a stack interval for multi-hit attacks;
  - elite and boss crowd-control resistance.
- **Jutsu numbers:**
  - chakra costs;
  - Water Prison's targeting (an area at the aim point?);
  - Storm Rush's target count and range.
- **Water:**
  - how Chakra Flow's bonus combines with normal flow and its ×0.65 diminishing;
  - whether its payoff also knocks back or slows.
- **Lightning:**
  - the movement-speed cap;
  - per-enemy bonus values;
  - stun diminishing returns.
- **Weaving:**
  - power-word names and recipes;
  - whether the fizzle still costs the 2-chakra puff ("weaving costs no chakra");
  - more power words later.
- **Tools:**
  - each tool's link and throw animations for both styles;
  - sword sheathing between links (sheathed reads unarmed, drawn costs every taijutsu pose);
  - tool upgrades as progression rewards.
- **Earth and Wind:** no enhancement or jutsu yet; they stay as data stubs.
- **Jutsu loadout and stance jutsu trees:** on hold in `02-progression.md` until we decide what a
  loadout chooses from when jutsu are nature-specific.
- **Keyboard and mouse** mapping for v0.5.
- **Forbidden jutsu:** still not designed. Twin weave no longer exists to cast them.
