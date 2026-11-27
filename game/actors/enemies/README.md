# Grunt encounters

Run the inherited training-room demo:

```powershell
& $env:GODOT --path game res://actors/enemies/grunt_test_room.tscn
```

The encounter locks the door and runs waves of 10, 15 and 20 grunts. Player damage and
combat attacks are supplied by T-017; the demo currently demonstrates approach and
telegraphed lunges. Grunts emit `attack_landed(target, hit)` and call a target's
`take_hit(hit)` when present, respecting `is_invulnerable()` when present.

`EnemyDef` supplies health, movement, damage, range, knockback resistance, element,
scene and attack timings. `GruntProfile` supplies extra melee and visual tunables;
`data/enemies/grunt_profile.tres` is the default profile. Actor instances get their
definition from the encounter director before entering the tree.

Shared incoming hit dictionary:

```gdscript
enemy.take_hit({
    "damage": 10.0,
    "knockback": Vector3(4.0, 0.0, 0.0), # horizontal velocity impulse
    "status": {"burn_dps": 3.0, "burn_duration": 2.0, "soak_duration": 3.0},
    "source": caster,
})
```

Status also accepts `slow_amount` (fraction removed), `slow_duration`, and
`stun_duration`. Durations refresh to the longer remaining duration; magnitudes
retain the stronger value until the status expires. `has_status()` accepts
`burning`, `soaked`, `slowed` and `stunned`. Death emits `died(position)` once.

`EncounterDirector` exposes `wave_counts`, `enemy_definitions`, optional local
`spawn_points`, fallback `spawn_radius`, and `wave_delay`. It automatically connects
`lock_changed` to a parent with `set_encounter_locked(bool)`, or an explicit `room`.
External enemy removal also releases wave slots. Empty waves are skipped.
