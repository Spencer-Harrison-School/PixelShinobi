# Architecture

Godot 4.7, GDScript, project root `game/`. Design: `docs/design/` v0.4.

## Scenes we work in (decision 41)

There are only two scenes to run. Everything else is a component scene (actors, shapes, UI).

| Scene | What it's for | Launch |
|---|---|---|
| **Shader Lab** `render/shader_lab.tscn` | The one dev and test scene: model and every clip, animation review (F2), hot-reloaded shaders with live uniforms, live combat against the sparring partner, jutsu and chakra words for all 5 natures, capture modes | `tools/launch_shader_lab.ps1` |
| **Arena** `rooms/arena_main.tscn` | The main scene: real play with the HUD, encounter waves of grunts, door lock, music and the visual settings panel | Godot's Run (F5), or `godot --path game` |

**New debug or test tooling extends the Shader Lab** (a new `ModelMode`, panel, toggle or
capture helper). Don't add standalone lab scenes. Offline capture scripts (for example
`art/characters/ronin_shinobi/capture_*.gd`) load the Shader Lab and call
`ShaderLabController.prepare_model_capture()`.

Shader Lab modes (`ShaderLabController.ModelMode`): Shinobi Mage (all clips), Grunt Enemy Dummy,
Attack Slash Arc Only, Fluid Combat / Live Controls, Jutsu & Chakra Words. Keys: Space or P play,
Tab nature, Q/E orbit, R reload shaders, G reload GLB animations, F1 resolution, F2 review
mode, H hide the UI.
Arena keys: Tab nature, F1 resolution, F2 visual settings, M mute music, R respawn.

## Folder layout

```
game/
├─ core/                Pure-logic systems where possible (no scene dependencies)
│  ├─ weave/            Sign, FlickDetector, WeaveInput, WeaveResult, ChakraWordMatcher,
│  │                    JutsuCast (+ legacy JutsuMatcher)
│  ├─ combat/           ChakraBar, ChakraWordState/Effects, InfusionState, Hit, StatusSet,
│  │                    NatureVerbs, VerbProfile, GroundPatch, MeleeHitbox, TaijutsuSelector,
│  │                    TaijutsuRouter, ContactChoreography, TimeScaleChannel
│  ├─ data/             Resource classes (Nature, JutsuDef, ChakraWordDef, TaijutsuStyle/Move,
│  │                    EnemyDef, ScrollDef, InfusionDef, MusicTrackDef, ClothSpring*, AnimationCatalog)
│  ├─ input/            GameInput: every input action, created in code
│  └─ audio/            AdaptiveMusicPlayer, MusicIntensity
├─ data/                .tres content (no code): natures/ jutsu/ chakra_words/ taijutsu/
│                       enemies/ scrolls/ combat/ cloth/ audio/
├─ jutsu/
│  ├─ shapes/           JutsuShape base, Wall, Infusion
│  └─ spawner/          JutsuSpawner: JutsuCast → nodes in the world
├─ actors/
│  ├─ player/           PlayerController (state machine), PlayerAnimator (upper-body weave
│  │  │                 layer), cloth springs/chains, overhead weave display
│  │  └─ model/         shinobi_mage.glb: the Ronin Shinobi runtime export
│  └─ enemies/          Grunt (+ GruntProfile), SparringPartner, TrainingDummy (tests)
├─ rooms/               arena_main, EncounterDirector, RoomCameraRig, RoomDoor, showcase props
├─ ui/                  CombatHUD, SageScrollWidget, damage numbers, visual settings panel
├─ render/              Pixel-art pipeline (docs/art/rendering-spec.md), shader lab,
│                       impact feedback, fireflies, materials, ramps, lab shaders
├─ audio/               Runtime hit and weave sounds
├─ tests/               GUT tests, mirroring the source folders
└─ addons/gut/          Test framework
```

`art/` (repo root) holds source art and the build scripts for the model, animation, audio and
music. Only exported runtime assets go into `game/`. `tools/` holds the launchers and test
runners.

## The jutsu pipeline (static buttons, decision 39)

```
LB / RB (GameInput.JUTSU_1/2)
   │
   ▼
PlayerController.cast_jutsu_slot(i)   carried_jutsu[i] (2 slots, MAX_ACTIVE_JUTSU_SLOTS)
   │                                  ChakraBar.spend(cost) gates it
   ▼
JutsuCast      (RefCounted) jutsu + rank + nature + aim + caster + active chakra word
   │
   ▼
JutsuSpawner   (node) instantiates the jutsu's shape scene with the cast
   │
   ▼
Shape scene    implements the shape; asks the nature for verbs (damage profile, control,
               ground effect, on-hit) through the shared NatureVerbs helper
```

## The weave pipeline (chakra words)

```
Hold RT (+ LT)
   │
   ▼
WeaveInput        (node) reads triggers + sticks through FlickDetector; emits sign flicks
   │                     (glyph trail, seal animation, note); on release emits a WeaveResult
   ▼
WeaveResult       { mode: SINGLE|TWIN, right: Array[int], left: Array[int] }
   │
   ▼
ChakraWordMatcher (pure, RefCounted) WeaveResult + the nature's words → MATCH (empowered if
   │                     twin) / FIZZLE / NONE
   ▼
ChakraWordState   the active word, its timer and multipliers (speed, damage taken, poise)
   │
   ▼
ChakraWordEffects on each landed strike: blast, cleave + heal, arcs, knockback, gust + bleed
```

Rules:
- The matchers never touch nodes; their behavior is covered by GUT tests.
- Signs are ints: `Sign.UP`, `RIGHT`, `DOWN`, `LEFT` (0–3).
- Chakra word recipes must be unique within a nature.
- Shapes never branch on a specific nature. They call `NatureVerbs`, so a new nature works on
  every existing shape. Hand-tuned exceptions live in `JutsuDef.nature_overrides`.
- `JutsuDef.recipe` and `JutsuMatcher` are legacy from woven casting. Nothing live uses them;
  remove them when convenient.

## Taijutsu

```
TaijutsuStyle  the moves, input buffer, context cone/range, aim-assist cone/range, hitbox scale
TaijutsuMove   damage, lunge + travel_curve, startup/active/recovery, contact markers, hitbox
               (+ extra_hitboxes), magnetism, reaction class, chakra flow
```

Light and heavy alternate freely. `TaijutsuSelector` picks the move deterministically (stance,
distance, recent history) and handles aim assist and magnetism; `TaijutsuRouter` runs it. A hit
reports to `ChakraBar.flow()`; with Martial Infusion active it also applies the nature's verbs
at infusion strength.

## Combat feel

- `TimeScaleChannel`: per-actor time scale with named, eased channels (hit stop, heavy
  anticipation, twin-weave slow-mo). The camera and VFX keep running.
- `CombatFeedbackProfile` (`render/default_combat_feedback_profile.tres`): all hit-stop, shake,
  rumble, flash and VFX numbers, per reaction class.
- `Hit.Reaction`: STUN, STAGGER, FLYBACK, POP_UP, KNOCKDOWN. Enemies switch state on it.

## Core data resources (`class_name`)

| Class | Purpose |
|---|---|
| `Nature` | Verbs (damage, control, ground effect, on-hit), material-slot colors, effect color |
| `JutsuDef` | Name, icon, shape scene, cost, per-rank stats, collision scales, `nature_overrides`, optional `InfusionDef` |
| `ChakraWordDef` | Nature, buff kind, recipe + twin recipe, duration, empowered scaling, per-buff tunables |
| `TaijutsuStyle` / `TaijutsuMove` | A stance and its moves (above) |
| `EnemyDef` | Stats, element, scene, telegraph timings |
| `ScrollDef` | A reward: seal scroll, rank-up or technique (not used yet) |
| `MusicTrackDef` | Stems and intensity layers for the adaptive music |
| `AnimationCatalog` | The base clips plus each style's moves; the Shader Lab's list comes from it |
| `WeaveResult`, `JutsuCast` | Runtime data (RefCounted, not saved) |

## Conventions

- Communicate through signals upward, and direct calls downward.
- Groups: `enemies`, `player`, `ground_effects`, `breakables`.
- Collision layers:
  1. world
  2. player
  3. enemies
  4. player_attacks (taijutsu + jutsu)
  5. enemy_attacks
  6. ground_effects (`GroundPatch`) **and** breakables (`JutsuShape.LAYER_BREAKABLES`, T-065).
     They share the layer by accident; give breakables layer 7 before breakable props land.
- Physics: 3D. The camera is fixed (see `render/`).
- There are no autoloads. Input actions are created by `GameInput.ensure_actions()`.
