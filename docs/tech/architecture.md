# Architecture

Godot 4.7, GDScript, project root `game/`. Design: `docs/design/` v0.3.

## Folder layout

```
game/
├─ core/            Pure-logic systems where possible
│  ├─ weave/        WeaveInput (sticks → signs), JutsuMatcher (signs → jutsu)
│  └─ combat/       ChakraBar, damage + hitboxes, nature verbs, reactions
├─ jutsu/
│  ├─ shapes/       Bullet, Wall, Flash, forbidden eruption scenes + scripts
│  └─ spawner/      JutsuSpawner: JutsuCast → nodes in the world
├─ data/            .tres content (no code)
│  ├─ natures/  jutsu/  scrolls/  taijutsu/  enemies/
├─ actors/
│  ├─ player/       Shinobi controller: combat state machine (move, dash, attack, weave, twin weave, hit-stun)
│  │  └─ model/     shinobi_mage.glb (from art/characters/shinobi/clean_export.py) + preview scene
│  └─ enemies/      Enemy base + melee / ranged / caster variants
├─ rooms/           Room scenes, encounter director (waves per room), doors, ground effects layer
├─ ui/              Chakra bar, known-jutsu scroll list, sign trail, reward draft
├─ debug/           Debug scenes (weave_lab.tscn: controller + sign weaving lab)
├─ render/          Pixel-art pipeline; modules and phases in docs/art/rendering-spec.md
├─ tests/           GUT tests, mirroring the source folders
└─ addons/gut/      Test framework
```

`art/` (repo root) holds source art. Only exported runtime assets go into `game/`.

## The jutsu pipeline

```
Controller sticks
   │
   ▼
WeaveInput     (node) reads triggers + sticks; emits sign flicks (for the glyph trail);
   │                  on trigger release emits a WeaveResult
   ▼
WeaveResult    { mode: SINGLE|TWIN, right: Array[int sign], left: Array[int sign] }
   │
   ▼
JutsuMatcher   (pure, RefCounted) WeaveResult + carried jutsu → matched JutsuDef or FIZZLE
   │
   ▼
JutsuCast      (RefCounted) jutsu + rank + nature + active seal scrolls + aim + caster
   │                  ChakraBar.spend(cost) gates it; a fizzle spends the small fizzle cost
   ▼
JutsuSpawner   (node) instantiates the jutsu's shape scene with the cast
   │
   ▼
Shape scene    implements the shape; asks the nature for verbs (damage profile, control,
               ground effect, on-hit) through a shared NatureVerbs helper
```

Rules:
- `JutsuMatcher` never touches nodes; its behavior is covered by GUT tests.
- Signs are ints: `UP`, `RIGHT`, `DOWN`, `LEFT`.
- Recipes must be unique across every `JutsuDef` in `data/jutsu/`. A test enforces this.
- Shapes never branch on a specific nature. They call `NatureVerbs`, so a new nature works on
  every existing shape. Hand-tuned exceptions live in `JutsuDef.nature_overrides`.

## Taijutsu

```
TaijutsuStyle  combo tree: root moves per input (light/heavy/dash-light/charge),
               each TaijutsuMove links to the next move per input within its cancel window
TaijutsuMove   damage, lunge, startup/active/recovery, cancel window, hitbox shape,
               is_finisher, chakra_flow amount, rhythm window (Flowing Palm)
```

The player's state machine runs moves from the style. A hit reports to `ChakraBar.flow()`;
finishers apply the nature's verb at taijutsu scale.

## Core data resources (`class_name`)

| Class | Purpose |
|---|---|
| `Nature` | Verbs (damage profile, control, ground effect, on-hit), material-slot colors for the mage, effect colors |
| `JutsuDef` | Name, shape scene, recipe (`Array[int]`), twin recipe (forbidden only), cost, per-rank stats, `nature_overrides` |
| `ScrollDef` | A reward: jutsu scroll (`JutsuDef`), seal scroll (passive effect), rank-up, or technique |
| `TaijutsuStyle` / `TaijutsuMove` | The combo tree and its moves (see above) |
| `EnemyDef` | Stats, element, scene, telegraph timings |
| `WeaveResult`, `JutsuCast` | Runtime data (RefCounted, not saved) |

The player model's material slots are: Cloak, Trim, Scarf, ScarfShadeA/B/C, Trousers, Hood,
Wraps, Leather, Ink, Eyes. `Nature` colors all of them by name (starting values are in
`art/characters/shinobi/palettes.json`).

## Conventions

- Communicate through signals upward, and direct calls downward.
- Groups: `enemies`, `player`, `ground_effects`.
- Collision layers:
  1. world
  2. player
  3. enemies
  4. player_attacks (taijutsu + jutsu)
  5. enemy_attacks
  6. ground_effects
- Physics: 3D. The camera is fixed (see `render/`).
