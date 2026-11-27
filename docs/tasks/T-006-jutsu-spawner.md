# T-006: Jutsu spawner + Bullet and Wall shapes

- **Owner:** claude
- **Status:** done
- **Branch:** `claude/T-006-jutsu-spawner`
- **Depends on:** T-003, T-022

## Goal

Build a `JutsuSpawner` that turns a `JutsuCast` into nodes, and the first two shapes:
- **Bullet:** a projectile along `aim`, with an aim-assist cone.
- **Wall:** a barrier placed in front of the player, perpendicular to `aim`.

Both shapes get all of their behavior from `NatureVerbs` (T-022) and never branch on a
specific nature.

## May touch

- `game/jutsu/`
- `game/tests/jutsu/`

## Done when

- [x] Ember and Tide Bullet and Wall all work in the test room, matching the table in the
      design doc §5. Grey-box visuals tinted with the nature's effect color are fine.
- [x] Rank (C/B/A) stats come from `JutsuDef`.
- [x] Adding a third nature needs no change to the shape scripts.

## Notes

- 2026-11-27 (claude):
  - `JutsuSpawner` (`jutsu/spawner/`) instantiates `cast.jutsu.shape_scene`, calls
    `setup(cast)`, and adds the shape to `world`. It knows nothing about specific jutsu or
    natures.
  - `JutsuShape` (`jutsu/shapes/jutsu_shape.gd`) is the base class. It resolves
    `NatureVerbs.for_cast()` and the rank stats.
  - `BulletShape`: a projectile with a 15° / 14 m aim-assist cone toward the nearest enemy. It
    delivers the verbs on hitting an enemy. On any impact, or at the end of its lifetime, it
    bursts into the nature's ground effect (Ember: fire patch; Tide: puddle).
  - `WallShape`: a barrier 2.5 m ahead, perpendicular to the aim. Its body is on the world
    layer, so it blocks movement and bullets. Enemies touching it get the verbs every 0.5 s,
    pushed away from the wall on their own side (Ember burns, Tide shoves, Spark stuns). My
    reading of "burns anything crossing it" for a wall that blocks: it burns anything touching
    it.
  - Stats per rank (C, B, A = ranks 1 to 3) come from `JutsuDef.ranks`. Neither shape branches
    on a nature. A test runs both shapes with a made-up fourth nature.
- **Outside the file list, with the human's go-ahead to finish:** I set `shape_scene` in
  `data/jutsu/bullet.tres` and `wall.tres`. This is the only edit outside `game/jutsu/` and
  `game/tests/jutsu/`.
- **Jutsu Lab** (`jutsu/lab/jutsu_lab.tscn`): it loads the test room unchanged and adds weave
  input, `JutsuMatcher`, the spawner, five training dummies and a HUD. N switches nature, R
  switches rank, T resets the dummies (D-pad right / up / down on a controller). Chakra isn't
  charged yet (T-016). Wiring casting into the player itself belongs to T-017's combat state
  machine. `TrainingDummy` stands in for T-007's grunt and uses `Hit` and `StatusSet` the way
  enemies should.
- Tests: `tests/jutsu/test_jutsu_shapes.gd` (15 tests: spawner, rank stats, aim assist, wall
  placement and push, physics hits for Ember and Tide, expiry, a new nature). All 64 tests pass
  headless. A scripted run of the lab cast Bullet and Wall in the real test room with no errors.
- Fix along the way: a bullet bursting inside a physics callback can't add a ground patch's
  Area3D, so the burst is deferred by one frame.
- Still needs the human: try the lab with a controller and judge whether it feels right.
