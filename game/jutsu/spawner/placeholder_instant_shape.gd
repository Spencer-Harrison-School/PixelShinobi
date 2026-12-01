class_name PlaceholderInstantShape
extends JutsuShape
## Placeholder instant jutsu shape (T-086, replaced by Water Prison in T-092).
## Proves power-word scaling (damage_scale, range_scale) and Hit.HitClass.JUTSU + attack_id.

signal expired

@export var cast_distance: float = 3.0

var effective_radius: float = 1.0
var effective_damage: float = 10.0
var hit_targets: Array[Node3D] = []
var age: float = 0.0
var _done: bool = false


func _ready() -> void:
	if cast == null:
		return
	var r_scale: float = cast.range_scale()
	effective_radius = maxf(0.25, stats.size * r_scale)
	effective_damage = cast.scaled_damage(stats.damage)
	var center: Vector3 = cast.origin + flat_aim() * (cast_distance * r_scale)
	center.y = cast.origin.y
	global_position = center
	_build_visual()
	_apply_pulse()


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = effective_radius
	sphere.height = effective_radius * 2.0
	sphere.material = effect_material(0.45)
	mesh.mesh = sphere
	add_child(mesh)


func _apply_pulse() -> void:
	for enemy: Node3D in enemies():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var offset: Vector3 = enemy.global_position - global_position
		offset.y = 0.0
		if offset.length() <= effective_radius:
			hit_targets.append(enemy)
			if enemy.has_method(&"take_hit"):
				enemy.call(&"take_hit", cast.make_hit(stats.damage, Vector3.ZERO, [], enemy.global_position))


func _physics_process(delta: float) -> void:
	if _done:
		return
	age += delta
	if age >= maxf(0.05, stats.lifetime):
		_done = true
		expired.emit()
		queue_free()
