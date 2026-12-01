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

`EnemyDef.attack_intent` picks the anticipation/contact/recovery keys in
`data/enemies/telegraphs/`. The current live attack remains a lunge. Strike, sweep, projectile
and area keys are presentation hooks for future attacks, not new attack gameplay.
`EnemyTelegraphProfile` sets the shared minor/strong/special/boss cue volume, pitch and pose
strength. `attack_cue` overrides a normal warning; `gathers_chakra` chooses the distinct chakra
cue (also overridable). Cues start once at wind-up and stop on a real interruption or death.
Turn off `color_enabled` on a local profile copy to inspect silhouettes without tint.
Rank feint/delay/variation/recovery fields on `EnemyDef` are deliberately inactive for now.

Movement shares `GroundMovement` and `RunMotion` with the player. Enemy pursuit still uses
`EnemyDef.move_speed`, with the same fast acceleration, facing along travel and launch/run/skid
behavior; `SparringPartner` uses the player's animation clips at its actual ground speed.
Voluntary velocity is separate from knockback. World-only step probes in
`data/movement/character_movement.tres` allow up to 0.3 m steps with 0.35 m floor snap. A clear
raised path, sufficient headroom and a walkable landing are required; actors are not stairs.
These settings also let the player walk/dash across the Shader Lab pedestal.

Graphical regression captures use the existing lab and arena:
`godot --path game -s res://tests/capture_t063_telegraphs.gd -- --output=C:/path/to/captures`.
They include color-free wind-up/contact/recovery poses, threat tiers, pedestal traversal and
enemy pursuit. Normal play testing remains in those same two scenes.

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
