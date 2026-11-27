# T-006: Jutsu spawner + Bullet and Wall shapes

- **Owner:** claude
- **Status:** todo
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

- [ ] Ember and Tide Bullet and Wall all work in the test room, matching the table in the
      design doc §5. Grey-box visuals tinted with the nature's effect color are fine.
- [ ] Rank (C/B/A) stats come from `JutsuDef`.
- [ ] Adding a third nature needs no change to the shape scripts.

## Notes
