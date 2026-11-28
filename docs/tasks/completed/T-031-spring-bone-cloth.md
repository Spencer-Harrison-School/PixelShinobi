# T-031: Spring-bone follow-through for the poncho and scarf

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-031-spring-bone-cloth`
- **Depends on:** T-018 (rig), T-030 (cloth trial verdict)

## Goal

Give the Shinobi Mage's poncho and scarf follow-through at gameplay scale. Use Godot's built-in
`SpringBoneSimulator3D` on the bones the rig already has. The mesh, the GLB and the authored
clips stay as they are, and no addon is needed. This is the option the human chose on
2026-11-27 after T-030 found that the current garments can't be simulated as real cloth (the
real-cloth rebuild is T-037).

The springs sit on top of the authored animation. Each clip's scarf and poncho pose is the
rest target. The springs add lag, overshoot and settle when the body accelerates, stops,
turns, dashes or kicks.

## Overlap with T-029 (fluid combat animation, codex)

`T-029-fluid-combat-animation.md` section 4, "Reactive cloth", asks for bone springs on this
same rig. That ticket isn't on `main` yet and is still `todo`. T-031 delivers the
spring-bone part of that section. Codex can build on it (tuning, more chains) or replace it.
Its other cloth items (topology and weight changes) belong to T-037.

## May touch

- `game/core/data/cloth_spring_chain.gd`, `cloth_spring_collider.gd`, `cloth_panel_spring.gd`,
  `cloth_spring_profile.gd` (new Resource types)
- `game/data/cloth/` (the Shinobi spring profile `.tres`)
- `game/actors/player/cloth_springs.gd` (new node that builds the simulator from a profile)
- `game/actors/player/cloth_panel_modifier.gd` (new SkeletonModifier3D for the poncho panels)
- `game/actors/player/player.tscn` (add the node; no other change)
- `game/debug/cloth_springs/` (a lab scene: routine, metrics, captures)
- `game/tests/actors/test_cloth_springs.gd`
- `docs/tasks/T-031-spring-bone-cloth.md`, `docs/tasks/README.md`

## Done when

- [x] Scarf: `ScarfLong1–3`, `ScarfSecond1–3` and `ScarfWind1–3` as spring chains (extended
      tips). Poncho: `PonchoFront` and `PonchoBack` as clamped hinged panels (see notes). All
      numbers live in `game/data/cloth/shinobi_cloth_springs.tres`, not in code.
- [x] Nothing passes through the body. The scarf chains collide with torso, hip and thigh
      capsules. The poncho panels can swing at most 1–2° toward the body (soft-limited),
      checked in a side view through a full run stride. No arm colliders (T-030 showed they
      tent the poncho).
- [x] It comes fully to rest. With the character frozen, 0 pixels change between frames at
      640×360 after it settles. This is the T-030 failure.
- [x] Teleports and respawns (a large jump in one physics frame) reset the springs instead of
      whipping them. Pause and `Engine.time_scale` changes don't blow them up.
- [x] Cost is measured against springs off in the same routine and is negligible (<0.2 ms).
- [x] Headless import is clean; the full GUT suite passes, with new tests for the profile,
      the build and the teleport reset.
- [ ] Human review of the follow-through at gameplay zoom and in close-up.

## Notes

- 2026-11-27 (claude): Ticket created; started on branch from `main` @ `1d52b34`.
- 2026-11-27 (claude): Implemented and tuned with the human watching the lab.
  - **Scarf:** Godot's `SpringBoneSimulator3D`, 3 chains, with torso, hip and thigh capsules.
  - **Poncho:** a free spring chain didn't work. When he runs, the front panel lags back
    into his hips and legs, and only its centre line can collide, so the hem passed straight
    through (the human saw this first). The panels now use `ClothPanelModifier`. Each
    panel's hem is a damped pendulum point in world space. The panel turns only about its own
    side axis, toward that point. Outward swing is capped at 35–40°; inward is capped at
    1–2°. Both limits ease in along `tanh`, so there's no visible hard stop. Damping is
    split in two: against the body (so it settles) and against the air (so it trails).
    Tuned to about 2 Hz with one overshoot: it trails as he sets off and swings forward as he
    stops. When the hem rests on its target it goes to sleep and leaves the bone exactly as
    animated.
  - **Clock:** the springs and the clips now run on the physics tick
    (`Skeleton3D.modifier_callback_mode_process` and `AnimationMixer.callback_mode_process`
    = physics, set by `ClothSprings.bind_model`). The player moves in `_physics_process`
    with no physics interpolation. Springs run per render frame saw their target move only on
    some frames, and the human saw that as jitter while moving. The clips have to be on the
    same clock, or the frames between ticks would show the pose without cloth. At 60 Hz this
    looks the same; on a faster display, animation now steps at 60 Hz, like the body already
    does. If physics interpolation is turned on later, revisit this.
  - **Lab:** `game/debug/cloth_springs/cloth_springs_lab.tscn` (`--side`, `--no-springs`,
    `--capture=`). It runs a scripted routine: idle, run with the game's 35 m/s² ramp, dash,
    light combo, charged kick, stop, fast turn, teleport.

  | Metric (lab, RTX 4060, Vulkan Forward+) | Springs off | Springs on |
  |---|---|---|
  | Changed pixels per frame, frozen, 640×360 | 0 | **0** (T-030 cloth: 8–28) |
  | Panel swing range in the routine | — | −1.8° … +36.2° (limits −1/−2, +35/+40) |
  | Panel swing reversals per second, steady run (jitter check) | — | 2.2 front, 4.3 back (stride rate) |
  | Panel modifier cost | — | ~0.01 ms per physics tick |
  | Whole frame, avg | 0.68–0.77 ms | 0.72–0.81 ms (within run-to-run noise) |

  - **Tests:** `tests/actors/test_cloth_springs.gd`, 8 tests. They cover profile bones,
    build and clock, the player scene, limits through a run and a stop, exact settle,
    teleport reset, and big or zero time steps. Full suite: 109/109.
  - **Open:** the scarf's look is only checked by eye. Reading bone poses after the frame
    returns the animated pose (Godot restores poses after modifiers), so the lab can't
    measure the scarf. The poncho's sideways sway from authored clips is unchanged; panels
    only add fore/aft swing. Human sign-off on feel is still pending.

- 2026-11-28: Closed during board cleanup at the human's request. Code is on main. Unchecked acceptance items were not verified; they are carried into T-038.
