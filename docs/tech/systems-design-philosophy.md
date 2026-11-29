# PixelMages Systems Design Philosophy

Read this before designing, changing, or reviewing a gameplay system, a shared runtime
component, or the way systems interact. Apply it alongside the
[combat implementation contract](../design/01-combat-and-magic.md#7-implementation-contract)
and the [architecture guide](architecture.md).

## Give each system a clear owner

Build small modules around responsibilities that can be understood and tested on their own.
Give each module clear inputs and outputs, and keep its internal complexity behind that
interface. Reuse a module when several callers need the same behavior. Generalize around
actual use cases so a one-off feature stays simple.

Keep rules together when they share state or invariants that must change together. A useful
boundary makes it easier to trace a rule, replace an implementation, or verify behavior in
isolation.

## Compose systems where they meet

Wire modules together in the scene or coordinator that owns the interaction. Follow the repo
convention of direct calls downward and signals upward. Give each coordinator a specific job,
such as running a room encounter or advancing the player's combat state. If two components
start reaching into each other's internals, put the interaction under a clear owner or
revisit the boundary.

The jutsu pipeline is the model. `WeaveInput` produces a sign sequence, `JutsuMatcher` resolves
it as pure logic, `JutsuCast` carries the cast data, and `JutsuSpawner` creates the shape scene.
Each stage has a job that can be inspected independently.

## Keep authored data easy to tune

For content-driven systems, sketch the resource fields and one real content entry before
building the runtime. Store values that designers tune together in the same resource or in
clearly linked resources. Use `.tres` definitions under `game/data/` for natures, jutsu, scrolls,
taijutsu styles and moves, and enemies. A new entry supported by the existing rules should
require only content changes.

Keep per-instance state such as current chakra, active move, and remaining recovery time with
its runtime owner. Treat shared definitions as read-only during play so changes to one actor's
state stay local to that actor.

## Make gameplay order explicit where it matters

When the order of operations can change a gameplay outcome, make it visible in the owning
state machine or coordinator. Use an explicit call sequence for consequential steps such as
resolving a cast, spending chakra, and spawning its shape. Signals work well for notifications
such as a sign flick updating the glyph trail. If listeners affect the same gameplay outcome,
put their required ordering under one owner.

Record the ordering rule where the interaction is implemented. Use focused tests for
order-sensitive behavior such as cancellation or resource spending.

## Let presentation follow gameplay

Gameplay owns combat state, hit windows, damage, and cast outcomes. Animation, sound, VFX,
and UI read that state or respond to gameplay events. For example, a taijutsu move's authored
timing defines when a hit can land, and the animation and effects express that timing. A
presentation change should be safe to make without changing combat outcomes.

## Keep the structure proportional to the work

Start with the smallest design that makes state ownership, tuning, and execution order clear.
Add a module or coordinator when it makes a real interaction easier to understand or change.
Improve existing boundaries when they get in the way of the task at hand.

Before implementation or review, answer these questions for the systems you touched.

- Who owns the state and the rules that change it?
- Where are the dependencies wired, and can the core rule be verified on its own?
- Where does a designer tune related values or add another content entry?
- Which operations depend on order, and where is that order defined?
- What gameplay state or events do presentation systems observe?
