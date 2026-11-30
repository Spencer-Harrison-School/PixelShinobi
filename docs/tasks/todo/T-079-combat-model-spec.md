# T-079: Combat model spec: enemy states, hit resolution and crowd control

- **Owner:** claude
- **Status:** todo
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
