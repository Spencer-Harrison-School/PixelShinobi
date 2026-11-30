# Combat model

Status: **draft for design v0.5 (T-079).** This is the shared rulebook for everything that
touches an enemy or the player in combat:
- enemy states and crowd control;
- what each class of hit does, and in what order;
- enhancement stacks;
- player attack states and cancels.

Design intent lives in [`01-combat-and-magic.md`](../design/01-combat-and-magic.md). This doc
says how it resolves. When a round 1 prototype finds a gap, the fix goes here, not into one
feature.

The human signed off the rules that went beyond the design doc on 2026-11-30.

## 1. Enemy state

An enemy has **one control state** at a time and any number of **overlays**.

**Control states** decide what the enemy can do:

| State | What it is | Today |
|---|---|---|
| **Free** | Acting normally. Grunt substates: approach, wind-up, lunge, recover | `Grunt.State.APPROACH`, `WINDUP`, `LUNGE`, `RECOVER` |
| **Reacting** | Playing an authored hit reaction: stun < stagger < pop-up < knockdown < flyback. Pop-up is "launched" | `HIT_STUN`, `STAGGER`, `POP_UP`, `KNOCKDOWN`, `FLYBACK` |
| **Stunned** | Crowd control: held for a timer (Overcharge payoff, Storm Rush aftershock) | `HIT_STUN` held by `StatusSet.STUNNED` |
| **Trapped** | Crowd control: held inside a Water Prison sphere | New |
| **Dead** | Gone; ignores hits | `DEAD` |

**Overlays** sit on top of any living state and never decide control:
- enhancement stacks (§4);
- damage-over-time and slow statuses (`StatusSet`: burning, soaked, slowed, bleeding);
- items stuck in the enemy (kunai, shuriken);
- the crowd-control immunity window (§3).

### State chart

```mermaid
stateDiagram-v2
    [*] --> Free
    Free --> Reacting: hit with a reaction
    Free --> Stunned: stun applied
    Free --> Trapped: trap applied
    Reacting --> Free: reaction ends, no crowd control left
    Reacting --> Stunned: reaction ends, stun time left
    Reacting --> Trapped: trap applied (the reaction finishes in place)
    Stunned --> Reacting: hit with a reaction
    Stunned --> Trapped: trap applied
    Stunned --> Free: stun ends
    Trapped --> Stunned: trap ends, stun time left
    Trapped --> Free: trap ends
    Free --> Dead: health reaches 0
    Reacting --> Dead: health reaches 0
    Stunned --> Dead: health reaches 0
    Trapped --> Dead: health reaches 0
    Dead --> [*]
```

- **Crowd-control timers keep running during a reaction.** A stunned enemy that gets kicked plays
  the reaction, then goes back to Stunned for whatever stun time is left. This is how the code
  already behaves.
- **Trapped takes priority over Stunned.** Both timers tick together. When the trap ends, any stun
  time left continues as Stunned.
- **Reactions inside a trap play in place.** A trapped enemy that gets hit plays its normal
  reaction animation, white flash and feedback, but doesn't travel. It stays Trapped throughout,
  so the reaction doesn't move it to Reacting.

### What each state allows

| State | Acts (moves, attacks) | Takes damage | Moved by knockback | Plays new hit reactions | Takes new crowd control | Takes stacks |
|---|---|---|---|---|---|---|
| Free | Yes | Yes | Yes | Yes | Yes | Yes |
| Reacting | No (its attack is cancelled) | Yes | Yes, plus the reaction's travel | Only an equal or stronger class (weak enemies) | Yes | Yes |
| Stunned | No | Yes | Yes | Yes | Yes (§3) | Yes |
| Trapped | No | Yes | **No**: the sphere holds it | **In place**: animation, flash and feedback, with no travel | Stun yes (runs underneath); a new trap refreshes | Yes |
| Dead | — | No | No | No | No | No |

**Trapped enemies can be hit.** Water Prison's point is a group of helpless targets for Chakra
Flow. Hits deal damage, add stacks and play reactions, but never move the enemy out of its
sphere.

## 2. Hit classes and resolution

Every hit carries a **class**:

| Class | Sources |
|---|---|
| **Direct** | Taijutsu, tool links, throws, the twin spin, the giant shuriken (thrown, swept, wired) |
| **Jutsu** | Contact hits of a jutsu: each Furnace Breath tick, Water Prison's trapping hit, each Storm Rush contact |
| **After-effect** | Anything a hit causes: Combustion explosions, enhancement payoff damage, Water Prison's damage ticks, Storm Rush aftershocks, nature-verb spreads and chains, ground patches, damage over time |

### Resolution order

A hit on an enemy resolves in this order. Each step says which classes run it.

| # | Step | Direct | Jutsu | After-effect |
|---|---|---|---|---|
| 1 | **Gate:** ignore the hit if the target is dead | ✓ | ✓ | ✓ |
| 2 | **Damage** (may kill; the later steps still run, see below) | ✓ | ✓ | ✓ |
| 3 | **Stacks:** +1 of the active nature's stack on the target, if this is an enhancement hit (§2, Attack instances) | ✓ | ✓ | — |
| 4 | **Enhancement triggers:** Fire's spread, Water's bonus chakra (enhancement hits only, §4) | ✓ | ✓ | — |
| 5 | **Chakra flow:** the base +5, with ×0.65 diminishing per target | ✓ | — | — |
| 6 | **Hit reaction and knockback**, if the state allows (§1) | ✓ | ✓ | ✓ |
| 7 | **Crowd control and statuses:** stun, trap, damage over time, slow (§3) | ✓ | ✓ | ✓ |
| 8 | **Stuck items:** return any kunai or shuriken stuck in the target | ✓ | ✓ | — |

Rules:
- **A killing hit still counts.** Steps 3–5 and 8 run even if step 2 killed the target:
  - a kill can set off its own Combustion explosion;
  - it still spreads Burning, grants Water's chakra and gives back stuck items.

  Death clears the target's stacks after the payoff.
- **Jutsu hits give no base chakra flow.** A spender shouldn't refund itself. Jutsu hits still
  run step 4, so Chakra Flow's per-hit bonus does pay out on jutsu hits. That makes Water the
  nature whose jutsu feed themselves, which fits its role.
- **Results go to the attacker, not to a global listener.** After resolving, the enemy calls
  `on_hit_resolved(enemy, hit, result)` on the hit's `source` when it has that method. The
  player's enhancement rules receive it there. Enemies spawned mid-room need no signal wiring,
  and nothing needs an autoload.
- **After-effects never feed back.** No stacks, no triggers, no chakra, no item return. This is
  what keeps Combustion and the other rules from looping. They can still play hit reactions and
  apply crowd control: Storm Rush's aftershock stun is an after-effect.
- Payoff damage from a stack reaching 3 is a **new after-effect hit**, resolved on its own.

### Attack instances

Every hit also carries an **attack instance id**: one id per swing, throw, spin or jutsu cast.

**Re-hit interval (damage).** An attack instance that stays in contact can hit the same enemy
again only after its own **re-hit interval**, set in the attack's data. Examples: the twin spin,
the giant shuriken (swept, thrown or wired), Furnace Breath's stream, ground patches. Furnace
Breath's ticks (about 10 a second) are its re-hit interval. One-shot strikes and throws hit each
enemy once.

**Enhancement hits (the stack interval).** A direct or jutsu hit is an **enhancement hit** if
its attack instance hasn't produced an enhancement hit on that enemy in the last **0.25 s**.
- Only enhancement hits run steps 3 and 4: they gain a stack, open Fire's spread and pay Water's
  bonus. Other hits still deal damage and run steps 5–8.
- Without this, Furnace Breath would cycle Burning 1 → 2 → 3 three times a second on every enemy
  in the stream and pay Water's bonus ten times a second.
- With it, the stream still stacks fast, and every separate kick or throw is its own instance, so
  it always adds its +1.

## 3. Crowd control

### Combining

- **A stun on a stunned enemy keeps the longer of the remaining and new durations.** Stuns never
  add together. This matches `StatusSet`'s existing rule.
- **A trap on a trapped enemy keeps the longer duration** in the same way.
- **A trap on a stunned enemy:** the trap takes over control, and the stun keeps ticking
  underneath (§1).
- **A stun on a trapped enemy:** recorded and ticking underneath. It only shows if it outlasts
  the trap.
- **Stunlock** (Furnace Breath) isn't crowd control. It's repeated stun-class *hit reactions*,
  which already chain on weak enemies. It ends when the hits stop.

### Resistance by tier

`EnemyDef.reaction_resistance` (WEAK, ELITE, BOSS) already exists. Crowd control uses the same
tiers:

| Tier | Stun and trap duration | After crowd control ends | Hit reactions (existing) |
|---|---|---|---|
| **Weak** | Full | No immunity | All classes |
| **Elite** | ×0.5 | **Immune to new crowd control for 4 s**, with a visible tell | Stagger at most |
| **Boss** | **Immune**: shakes instead. Water Prison still deals its damage ticks without holding the boss | — | Knockdown-class only |

- This changes the current code, where elites ignore stuns completely. Under v0.5 three jutsu and
  Overcharge all stun, and natures would feel empty against elites if none of it landed.
- A boss "break" meter (crowd control builds it until the boss is stunned briefly) is a later
  idea, not part of round 1.

## 4. Enhancement stacks

Stacks belong to the player's active enhancement and sit on enemies. Their names in data and code
are `combustion`, `saturation` and `charge`, so they don't collide with `StatusSet.BURNING` (the
damage-over-time status). The design names (Burning, Saturated, Charged) are for players.

### Shared rules

- **Gain:** step 3 of resolution, only for enhancement hits (§2) while the enhancement is active.
- **Count:** 0–3. **At 3** the nature's payoff fires, and the enemy's stacks reset to 0.
- **Decay:** **all** of an enemy's stacks drop off together **4 s after its last gain**. Any
  gain, including a gain from Fire's spread, restarts its timer.
- **The enhancement ends:** no new gains. Existing stacks keep decaying on their own timers.
  Payoffs can't fire after the enhancement ends, because there are no gains.
- **Death:** the payoff resolves first (§2), then the enemy's stacks are discarded.

### Fire: Combustion (`combustion`)

- **Every gain** spawns an explosion centred on that enemy, as an after-effect: small at 1 and 2,
  large at 3, then reset.
- **Spread:** an enhancement hit opens a spread if **at least 0.5 s** has passed since the last
  spread. Every **other** enemy with at least 1 stack gains +1.
  - The spread is resolved **at the end of the physics frame**. It skips every enemy that gained
    from an enhancement hit that frame, so an enemy hit by an AoE swing gets only its own +1,
    never its own +1 plus the spread.
  - An enemy whose stacks were reset by a payoff that frame is at 0, so the spread skips it.
  - Spread gains are ordinary gains: they explode and can reach 3.
  - Explosions are after-effects, so they never open a spread.

### Water: Chakra Flow (`saturation`)

- **Bonus chakra per enhancement hit** (step 4) = `bonus_per_enemy × (number of enemies with at
  least 1 stack)`, counted after this hit's own gain.
- **At 3:** light water damage (an after-effect) and a large chakra burst, then reset.
- Whether the bonus also follows the ×0.65 per-target diminishing is open (design §11). T-085
  builds it as a toggle.

### Lightning: Overcharge (`charge`)

- **Speed:** recounted every frame from the number of enemies with at least 1 stack:
  - movement speed: `bonus_per_enemy × count`, **capped**;
  - attack speed: `bonus_per_enemy × count`, **not capped**. The animation may have its own
    playback-rate limit.
- **At 3:** lightning damage (an after-effect) and a stun on that enemy, then reset.
- A stun from the payoff loses a stack-carrying enemy from the count. That tradeoff is intended.

## 5. Player attack states

| State | Covers | Invulnerable | Ends or cancels into |
|---|---|---|---|
| **Move** | Running, idle, skid | No | Anything |
| **Dash** | 4 m lunge, 0.16 s | First 0.12 s | Buffered attack or cast when it ends. 0.4 s cooldown |
| **Attack: light** | Chain positions 1–3 | No | Dash: startup, active and recovery (T-060). Next X, Y or B at the move's link window. Jutsu: recovery |
| **Attack: tool link (Y)** | Kunai, shuriken, sword, giant shuriken links | No | Same as light |
| **Attack: throw (B)** | Kunai, shuriken, giant shuriken throws | No | Same as light. Ends early if out of ammo |
| **Attack: twin spin (B, sword)** | Startup, spin, recovery | **While spinning only** | Dash: recovery only. Nothing cancels the spin itself |
| **Weave** | RT held, legs at 78% | No | Dash cancels it free. **A hit-stun ends it and loses the signs in progress**; words already stored stay |
| **Jutsu: instant** | Water Prison cast pose | No | Dash: recovery |
| **Jutsu: channel** | Furnace Breath, 3 s, walking with a slowed turn | No | **Dash or hit-stun ends it**; the chakra stays spent. No attacking or weaving while channelling |
| **Jutsu: rush** | Storm Rush | **Whole rush** | Nothing. It always runs to its end. **It can only start with at least one enemy in range**; otherwise the press does nothing and spends no chakra |
| **Hit-stun** | The player was hit | No | Nothing until it ends |
| **Dead** | — | — | — |

- **The light chain** (design §2): the position advances on X. It's held through tool moves, the
  dash and casts, and resets after light 3. **The 0.8 s idle timer only counts in Move.** It
  starts when the last action ends, so a 3 s Furnace Breath or a long Storm Rush doesn't reset
  the chain by itself.
- **The wire is an overlay, not a state.** While the giant shuriken is in flight, holding LT
  steers it in any state except Dead. Two things drop the wire:
  - **starting a weave**, because both use the right stick;
  - **releasing LT**.

  Getting hit doesn't drop it.
- **Input priority** (from T-060, updated):
  1. lockouts (Dead, Hit-stun);
  2. dash;
  3. the Weave, Dash, Rush and Channel lockouts;
  4. jutsu slots;
  5. X > Y > B (one melee action per tick).

## 6. Components for T-081

Built in T-081:
- **`Hit`** (`core/combat/hit.gd`): `HitClass`, `ATTACK_ID`, `next_attack_id()`, and the
  optional `STACK`, `STACK_DECAY` and `STACK_COLOR` keys the enhancement rules set on hits.
- **`RehitTracker`**: the re-hit interval. The player's swing uses it with an INF interval.
  Wall and `GroundPatch` keep their own per-body intervals.
- **`EnemyControl`** with **`CrowdControlProfile`** (`data/combat/crowd_control.tres`).
- **`EnhancementStacks`** with **`EnhancementStackProfile`**
  (`data/combat/enhancement_stacks.tres`).
- **`HitResolution`**: result keys, `report()` and `apply_statuses()`, which routes stun and trap
  statuses to `EnemyControl`.
- **`StackPips`**: a debug pip readout.
- The player's `on_hit_resolved()` re-emits every result as its `hit_resolved` signal.

The table below is the plan T-081 started from.

| Component | What it does | From today's code |
|---|---|---|
| **`Hit`** | Add `HIT_CLASS` (`enum HitClass { DIRECT, JUTSU, AFTER_EFFECT }`) and `ATTACK_ID`. `Hit.make()` takes the class explicitly | Extends `game/core/combat/hit.gd` |
| **Hit sources** | Taijutsu and tools: direct. Jutsu shapes: jutsu. `NatureVerbs` spreads and chains, `GroundPatch` ticks and chakra-word effects: after-effect | Each call site sets its class |
| **`EnemyControl`** (new, pure) | Stun and trap timers, the combining rules (§3), tier resistance and immunity. Queries: `can_act()`, `takes_knockback()`, `takes_reactions()`, `control_state()` | Takes over `STUNNED` from `StatusSet`. `StatusSet` keeps damage over time, soaked, slowed and bleeding |
| **`CrowdControlProfile`** (new resource) | Duration multiplier, immunity window and immunity per tier | Read by tier from `EnemyDef.reaction_resistance` |
| **`EnhancementStacks`** (new, pure) | One enemy's count, decay timer, per-attack-instance enhancement-hit interval, `gained(count)` and `paid_off()` signals | New |
| **Re-hit interval** | A per-attack-instance, per-enemy damage interval for attacks that stay in contact | Generalises `_hit_targets_this_swing` and `GroundPatch`'s ticking |
| **Enemy hit resolution** | Enemies resolve hits in §2's order, then call `on_hit_resolved(enemy, hit, result)` on the hit's source. The result says whether it killed and whether it was an enhancement hit. Grunt, Sparring Partner and the dummies all follow it | Restructures `Grunt.take_hit()` |
| **Enhancement rules** (T-085) | A player-side node that receives `on_hit_resolved`. It runs Fire's end-of-frame spread, Water's bonus and Lightning's count | New. Not an autoload |

Unit tests in T-081 cover:
- the resolution order per class;
- crowd-control combining and resistance;
- stack decay, payoff and the enhancement-hit interval;
- the re-hit interval;
- that after-effects add nothing;
- that a trapped enemy plays reactions without moving.

## 7. Open

- **Water Prison targeting:** an area at the aim point is the starting assumption. Its radius and
  how many it can hold are for T-086.
- **A boss break meter** (later).
- **Player crowd control:** what enemy stuns do to the player. Not needed until enemies have
  them.
