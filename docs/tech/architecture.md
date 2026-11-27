# Architecture

Godot 4.7, GDScript, project root `game/`.

## Folder layout

```
game/
├─ core/            Weave pipeline + shared systems (pure logic where possible)
│  ├─ weave/        WeaveInput (stick → runes), RuneResolver (runes → SpellSpec)
│  └─ combat/       Damage, marks, reactions, mana
├─ spells/
│  ├─ forms/        Bolt, Sigil, Ward, Call scenes + scripts (hooks: on_hit/on_end/on_tick)
│  └─ spawner/      SpellSpawner: SpellSpec → nodes in the world
├─ data/            .tres content (no code)
│  ├─ natures/  runes/  modifiers/  seals/  enemies/  hats/
├─ actors/
│  ├─ player/       Mage controller, auto-cast, hat (mana display)
│  └─ enemies/      Slime base + variants
├─ arena/           Arena scene, wave director, ground effects layer
├─ ui/              Level-up draft, spellbook, HUD bits not on the hat
├─ render/          Pixel-art pipeline; modules and phases defined in docs/art/rendering-spec.md
├─ tests/           GUT tests, mirroring the source folders
└─ addons/gut/      Test framework
```

`art/` (repo root) holds source art: `.blend` files and palettes. Only exported runtime assets
go into `game/`.

## The weave pipeline

```
Controller sticks
   │
   ▼
WeaveInput            (node) reads triggers + sticks and emits rune flicks;
   │                         on trigger release it emits a WeaveResult
   ▼
WeaveResult           { mode: SINGLE|TWIN, right: Array[Rune], left: Array[Rune] }
   │
   ▼
RuneResolver          (pure, RefCounted) WeaveResult + Nature + active modifiers + seal table
   │                         produces a SpellSpec
   ▼
SpellSpec             (data tree) form, amplify level, nature, grafts (child SpellSpecs per hook),
   │                         flags (resonance, seal id)
   ▼
SpellSpawner          (node) instantiates form scenes, wires grafts to hooks
```

Rules:
- `RuneResolver` never touches nodes. All of its behavior is covered by GUT tests.
- A graft is a child `SpellSpec` attached to a hook of its parent form:
  - ↑↓ → `Bolt{ on_hit: Sigil }`
  - ↓↑ → `Sigil{ on_tick: Bolt }`
- Each form has a **default graft hook**, defined in its rune resource, so the grammar stays
  data-driven.
- Amplify raises the `amplify` level. Each form's resource maps the level to stats
  (count, size, duration).

## Core data resources (`class_name`)

| Class | Purpose |
|---|---|
| `Nature` | Element identity: auto-cast, mark, ground effect, trait, per-form overrides |
| `Rune` | Direction, form scene, default graft hook, per-amplify stats |
| `SpellSpec` | Resolver output (RefCounted, not saved) |
| `RuneModifier` | Draft upgrades that alter specs (e.g. "Bolts pierce") |
| `Seal` | Nature + left sequence + right sequence → a special SpellSpec override |
| `EnemyDef` | Stats, element, scene |
| `Hat` | Nature + passive |

## Conventions

- Communicate through signals upward, and direct calls downward.
- Groups: `enemies`, `player`, `ground_effects`.
- Collision layers:
  1. world
  2. player
  3. enemies
  4. player_spells
  5. enemy_attacks
  6. ground_effects
- Physics: 3D. The camera is fixed (see `render/`).
