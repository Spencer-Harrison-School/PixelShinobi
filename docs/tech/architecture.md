# Architecture

Godot 4.7, GDScript, project root `game/`.

## Folder layout

```
game/
├─ core/            Weave pipeline + combat systems (pure logic where possible)
│  ├─ weave/        WeaveInput (stick → runes), RuneResolver (runes → SpellSpec)
│  └─ combat/       Damage, hitboxes, marks, reactions, ChakraGauge, chakra wisps
├─ spells/
│  ├─ forms/        Bolt, Seal, Ward, Call scenes + scripts (hooks: on_hit/on_end/on_tick)
│  └─ spawner/      SpellSpawner: SpellSpec → nodes in the world
├─ data/            .tres content (no code)
│  ├─ natures/  runes/  modifiers/  seals/  taijutsu/  enemies/  palettes/
├─ actors/
│  ├─ player/       Shinobi controller: state machine (move, dash, taijutsu, weave, hit-stun)
│  │  └─ model/     shinobi_mage.glb (from art/characters/shinobi/clean_export.py) + preview scene
│  └─ enemies/      Enemy base + melee / ranged / caster variants
├─ rooms/           Room scenes, encounter director (waves per room), doors, ground effects layer
├─ ui/              Reward draft, spellbook, chakra fallback ring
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
  - ↑↓ → `Bolt{ on_hit: Seal }`
  - ↓↑ → `Seal{ on_tick: Bolt }`
- Each form has a **default graft hook**, defined in its rune resource, so the grammar stays
  data-driven.
- Amplify raises the `amplify` level. Each form's resource maps the level to stats
  (count, size, duration).

## Core data resources (`class_name`)

| Class | Purpose |
|---|---|
| `Nature` | Element identity: mark, taijutsu finisher effect, dash effect, ground effect, per-form overrides |
| `Rune` | Direction, form scene, default graft hook, per-amplify stats |
| `SpellSpec` | Resolver output (RefCounted, not saved) |
| `RuneModifier` | Draft upgrades that alter specs (e.g. "Bolts pierce") |
| `SealTechnique` | Nature + left sequence + right sequence → a special SpellSpec override |
| `EnemyDef` | Stats, element, scene, chakra wisp count |
| `TaijutsuDef` | A combo string: per-hit damage, lunge, timing windows, finisher hook |
| `Palette` | Material-slot colors for the Shinobi Mage (see `art/characters/shinobi/palettes.json`) |

The player model's material slots are: Cloak, Trim, Scarf, ScarfShadeA/B/C, Trousers, Hood,
Wraps, Leather, Ink, Eyes. Palettes and render-pipeline materials override them by name.

## Conventions

- Communicate through signals upward, and direct calls downward.
- Groups: `enemies`, `player`, `ground_effects`, `chakra_wisps`.
- Collision layers:
  1. world
  2. player
  3. enemies
  4. player_attacks (taijutsu + spells)
  5. enemy_attacks
  6. ground_effects
- Physics: 3D. The camera is fixed (see `render/`).
