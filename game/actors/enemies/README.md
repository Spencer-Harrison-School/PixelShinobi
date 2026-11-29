# Grunt encounters

See grunts in play in the main arena (`res://rooms/arena_main.tscn`, the project's main scene),
where the encounter locks the door and runs waves of grunts. Single-enemy work (hit
reactions, sparring partner, dummies) belongs in the Shader Lab's Fluid Combat and Jutsu &
Chakra Words modes (`tools/launch_shader_lab.ps1`). `TrainingDummy` (`training_dummy.gd`) is a
minimal `take_hit` target for tests.

Grunts emit `attack_landed(target, hit)` and call a target's
`take_hit(hit)` when present, respecting `is_invulnerable()` when present.

`EnemyDef` supplies health, movement, damage, range, knockback resistance, element,
scene and attack timings. `GruntProfile` supplies extra melee and visual tunables;
`data/enemies/grunt_profile.tres` is the default profile. Actor instances get their
definition from the encounter director before entering the tree.

Incoming hits use the shared `Hit` format (`game/core/combat/hit.gd`). Build them with
`Hit.make()` or `NatureVerbs.make_hit()` instead of writing dictionaries by hand:

```gdscript
enemy.take_hit(Hit.make(10.0, Vector3(4.0, 0.0, 0.0), [StatusSet.burning(2.0, 3.0)], caster))
```

`status` is an array of `StatusSet` entries (burning, soaked, slowed, stunned). Each grunt
holds a `StatusSet` (`statuses`): re-applying a status keeps the longer duration and the
stronger dps or amount, burn damage ticks every physics frame, and a stun holds the grunt
in hit-stun. `has_status()` accepts `burning`, `soaked`, `slowed` and `stunned`, and
`status_changed(id, active)` fires as statuses start and end. Death emits `died(position)`
once.

`EncounterDirector` exposes `wave_counts`, `enemy_definitions`, optional local
`spawn_points`, fallback `spawn_radius`, and `wave_delay`. It automatically connects
`lock_changed` to a parent with `set_encounter_locked(bool)`, or an explicit `room`.
External enemy removal also releases wave slots. Empty waves are skipped.
