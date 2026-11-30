# T-079: Combat model spec: enemy states, hit resolution and crowd control

- **Owner:** claude
<<<<<<<< HEAD:docs/tasks/completed/T-079-combat-model-spec.md
- **Status:** done
========
- **Status:** review
>>>>>>>> gemini/T-087-pixel-render-experiments:docs/tasks/in-progress/T-079-combat-model-spec.md
- **Branch:** `claude/T-079-combat-model-spec`
- **Depends on:** none (design v0.5, decision 43)

## Goal

Write the shared rules every v0.5 system uses when it touches an enemy:
- what states an enemy can be in;
- what each hit class does, and in what order;
- how stuns and traps combine.

Write it before T-081 builds them. Enhancements, tools and jutsu then share one model, and none
invents its own "stunned" flag.

## May touch

- `docs/tech/combat-model.md` (new)
- `docs/design/01-combat-and-magic.md` §6 and §11: add a link to the spec only, and move
  questions the spec settles out of §11
- `docs/decisions.md`: a `PROPOSED` row if the spec changes a design rule

## Done when

- [ ] **An enemy state chart** (Mermaid `stateDiagram-v2`) covering at least:
  - normal, hit reaction (the existing stun < stagger < pop-up < knockdown < flyback classes),
    stunned, trapped (Water Prison), launched, dead.
  - For each state, how it is entered and how it exits.
- [ ] **A per-state table** saying what each state allows: can the enemy act, be hit, be moved
  by knockback, take new hit reactions, take new crowd control?
- [ ] **A hit-resolution table:** for each hit class (direct, jutsu, after-effect), the steps in
  order: damage → stacks → enhancement triggers → chakra flow → hit reaction → crowd control →
  stuck-item return. Each step says whether that class runs it.
- [ ] **Stack rules** written as rules a test can check:
  - decay;
  - the payoff at 3;
  - Fire's spread (the hit enemy gets only its own +1, every other Burning enemy gets +1, gated
    to once per 0.5 s);
  - after-effects never adding stacks.
- [ ] **Crowd-control rules:**
  - What happens when a stun lands on a stunned or trapped enemy: refresh, extend or ignore.
  - A proposal for elite and boss resistance: diminishing returns or a resistance meter.
- [ ] **Player attack states:** light, tool link, throw, twin spin, weave, channelled jutsu,
  dash, hit-stun. Say what each can cancel into, and where invulnerability applies (dash,
  twin spin while spinning, Storm Rush).
- [ ] Settles or explicitly leaves open the §11 questions it covers:
  - Water Prison ticks and Storm Rush aftershocks as after-effects;
  - whether trapped enemies can be hit;
  - whether jutsu hits give chakra flow.
- [ ] Names the components T-081 should build. Uses the existing `Hit` and `StatusSet` in
  `game/core/combat/` where they fit, and says what changes in them.

## Notes

Keep it short: one diagram and tables. The round 1 prototypes will find gaps; they go back into
this doc, not into each feature.

### 2026-11-30 (claude)

Drafted `docs/tech/combat-model.md`:
- **Enemy state:** one control state (Free, Reacting, Stunned, Trapped, Dead) plus overlays:
  stacks, statuses, stuck items, the crowd-control immunity window. Includes a Mermaid chart
  and a per-state table.
- **Hit resolution:** an 8-step order per hit class (direct, jutsu, after-effect), plus attack
  instance ids.
- **Crowd control:** combining rules and resistance by tier.
- **Stacks:** the shared stack rules and each nature's rules, including Fire's end-of-frame
  spread with same-frame exclusion.
- **Player states:** attack states, cancels and invulnerability.
- **For T-081:** the components to build.

Design §6 links the spec. Design §11 points at the spec's proposed rules.

Proposed rules waiting for the human:
- trapped enemies can be hit;
- no base chakra flow on jutsu hits;
- a 0.25 s per-attack-instance stack interval;
- elites take crowd control at ×0.5 then are immune for 4 s, and bosses are immune;
- hit-stun ends a weave or a channel;
- jutsu can cancel attack recovery.

Status: review.

### 2026-11-30 (claude): review and sign-off

The human approved all six proposed rules, with one change: trapped enemies play their normal
hit reaction, flash and feedback in place, without knockback or travel. Recorded as decision 44.

Fixes from self-review:
- **Re-hit interval (new):** a damage interval for attacks that stay in contact (spin, giant
  shuriken, stream, ground patches). Before, nothing said how often they hit.
- **Enhancement hits:** the 0.25 s interval now gates all of steps 3–4. Before, only stacks were
  throttled, so Water's bonus and the spread would still fire on every tick.
- **Spread exclusion:** enemies are skipped for the same-frame spread only if they *gained* that
  frame, not if they were merely hit.
- **Chain idle timer:** counts only in Move, so long casts don't reset the chain.
- **Storm Rush:** needs an enemy in range to start; otherwise the press spends nothing.
- **Hit results:** enemies call `on_hit_resolved` on the hit's source instead of a group signal,
  so enemies spawned mid-room need no wiring.
- **The trap** no longer cuts a reaction in the state chart.
<<<<<<<< HEAD:docs/tasks/completed/T-079-combat-model-spec.md

Merged to `main` at the human's request (2026-11-30). Status: done.
========
>>>>>>>> gemini/T-087-pixel-render-experiments:docs/tasks/in-progress/T-079-combat-model-spec.md
