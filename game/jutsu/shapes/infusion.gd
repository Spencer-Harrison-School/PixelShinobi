class_name InfusionJutsu
extends Node3D
## A normal spawned jutsu shape that applies a timed effect to its caster.
var cast: JutsuCast
func setup(p_cast: JutsuCast) -> void:
	cast = p_cast

func _ready() -> void:
	if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method("activate_infusion"):
		cast.caster.call("activate_infusion", cast.nature, cast.jutsu.infusion)
	queue_free()
