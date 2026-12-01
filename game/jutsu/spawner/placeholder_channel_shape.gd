class_name PlaceholderChannelShape
extends JutsuShape
## Placeholder channelled jutsu shape (T-086, replaced by Furnace Breath in T-091).
## Follows the caster's facing while channelling, ticks Jutsu-class hits, and stops on cancel.

signal expired

@export var tick_interval: float = 0.2
@export var stream_width: float = 1.4

var effective_length: float = 4.0
var effective_width: float = 1.4
var effective_damage: float = 8.0
var duration: float = 3.0
var age: float = 0.0
var cancelled: bool = false
var ticks_fired: int = 0
var _tick_timer: float = 0.0
var _done: bool = false


func _ready() -> void:
	if cast == null:
		return
	var r_scale: float = cast.range_scale()
	effective_length = maxf(0.5, stats.size * r_scale)
	effective_width = maxf(0.4, stream_width * r_scale)
	effective_damage = cast.scaled_damage(stats.damage)
	duration = cast.jutsu.channel_duration if cast.jutsu != null else maxf(0.1, stats.lifetime)
	_sync_to_caster()
	_build_visual()


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(effective_width, 0.8, effective_length)
	box.material = effect_material(0.55)
	mesh.mesh = box
	mesh.position = Vector3(0.0, 0.9, -effective_length * 0.5)
	add_child(mesh)


func _physics_process(delta: float) -> void:
	if _done or cancelled:
		return
	_sync_to_caster()
	age += delta
	_tick_timer += delta
	if _tick_timer >= tick_interval:
		_tick_timer -= tick_interval
		_fire_tick()
	if age >= duration:
		_finish(false)


func cancel_cast() -> void:
	if _done:
		return
	cancelled = true
	_finish(true)


func _finish(was_cancelled: bool) -> void:
	if _done:
		return
	_done = true
	if not was_cancelled and cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"end_channel"):
		cast.caster.call(&"end_channel", self)
	expired.emit()
	queue_free()


func _sync_to_caster() -> void:
	if cast == null or not is_instance_valid(cast.caster):
		return
	var dir: Vector3 = flat_aim()
	var caster_facing: Variant = cast.caster.get(&"facing")
	if caster_facing is Vector3 and not (caster_facing as Vector3).is_zero_approx():
		var flat := Vector3((caster_facing as Vector3).x, 0.0, (caster_facing as Vector3).z)
		if not flat.is_zero_approx():
			dir = flat.normalized()
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), cast.caster.global_position)


func _fire_tick() -> void:
	ticks_fired += 1
	var forward: Vector3 = -global_transform.basis.z
	var right: Vector3 = global_transform.basis.x
	for enemy: Node3D in enemies():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		var rel: Vector3 = enemy.global_position - global_position
		rel.y = 0.0
		var along: float = rel.dot(forward)
		var across: float = absf(rel.dot(right))
		if along >= 0.0 and along <= effective_length and across <= effective_width * 0.5:
			if enemy.has_method(&"take_hit"):
				enemy.call(&"take_hit", cast.make_hit(stats.damage, Vector3.ZERO, [], enemy.global_position))
