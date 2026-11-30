class_name ChakraWordEffects
extends RefCounted
## Retired in T-084: v0.4 chakra word strike buffs (Blaze Detonation, Abyssal Cleave,
## Volt Velocity, Iron Bastion, Rending Squall) are removed.
## Nature enhancements are implemented by T-085; kept as a no-op stub for lab compatibility.


static func on_attack_hit(_state: ChakraWordState, _base_damage: float, _primary_target: Node3D,
		_hit_pos: Vector3, _aim_dir: Vector3, _caster: Node3D, _world: Node) -> Dictionary:
	return {"triggered": false}
