class_name PlaceholderRushShape
extends JutsuShape
## Placeholder rush jutsu shape (T-086, replaced by Storm Rush in T-093).
## Drives the caster's position from target to target while invulnerable and uncancellable.

signal expired

@export var hop_duration: float = 0.1
@export var max_targets: int = 6

var effective_range: float = 8.0
var effective_damage: float = 8.0
var targets: Array[Node3D] = []
var hit_targets: Array[Node3D] = []
var _current_index: int = 0
var _hop_elapsed: float = 0.0
var _hop_start: Vector3 = Vector3.ZERO
var _done: bool = false


static func find_targets(origin: Vector3, max_range: float, tree: SceneTree, limit: int = 6) -> Array[Node3D]:
	var found: Array[Node3D] = []
	if tree == null or not is_finite(max_range) or max_range <= 0.0:
		return found
	var scored: Array[Dictionary] = []
	for node: Node in tree.get_nodes_in_group(&"enemies"):
		if not node is Node3D or not is_instance_valid(node) or node.is_queued_for_deletion():
			continue
		if node is Grunt and (node as Grunt).state == Grunt.State.DEAD:
			continue
		var enemy: Node3D = node as Node3D
		var offset: Vector3 = enemy.global_position - origin
		offset.y = 0.0
		var dist: float = offset.length()
		if dist <= max_range:
			scored.append({"enemy": enemy, "dist": dist})
	scored.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	for i: int in range(mini(limit, scored.size())):
		found.append(scored[i]["enemy"] as Node3D)
	return found


func _ready() -> void:
	if cast == null:
		return
	var base_range: float = cast.jutsu.rush_range if cast.jutsu != null else stats.size
	effective_range = maxf(0.5, base_range * cast.range_scale())
	effective_damage = cast.scaled_damage(stats.damage)
	var origin: Vector3 = cast.caster.global_position if is_instance_valid(cast.caster) else cast.origin
	targets = find_targets(origin, effective_range, get_tree(), max_targets)
	_hop_start = origin
	global_position = origin
	_build_visual()
	if targets.is_empty():
		_finish()


func _build_visual() -> void:
	var mesh := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.55
	sphere.height = 1.1
	sphere.material = effect_material(0.7)
	mesh.mesh = sphere
	mesh.position = Vector3(0.0, 0.9, 0.0)
	add_child(mesh)


func _physics_process(delta: float) -> void:
	if _done:
		return
	if cast == null or not is_instance_valid(cast.caster):
		_finish()
		return
	while _current_index < targets.size() and (not is_instance_valid(targets[_current_index]) or targets[_current_index].is_queued_for_deletion()):
		_current_index += 1
	if _current_index >= targets.size():
		_finish()
		return
	var target: Node3D = targets[_current_index]
	_hop_elapsed += delta
	var t: float = clampf(_hop_elapsed / maxf(0.01, hop_duration), 0.0, 1.0)
	var goal: Vector3 = Vector3(target.global_position.x, _hop_start.y, target.global_position.z)
	var pos: Vector3 = _hop_start.lerp(goal, t)
	var dir: Vector3 = goal - _hop_start
	dir.y = 0.0
	if cast.caster.has_method(&"set_rush_position"):
		cast.caster.call(&"set_rush_position", pos, dir.normalized() if not dir.is_zero_approx() else flat_aim())
	else:
		cast.caster.global_position = pos
	global_position = pos
	if t >= 1.0:
		if not hit_targets.has(target):
			hit_targets.append(target)
			if target.has_method(&"take_hit"):
				target.call(&"take_hit", cast.make_hit(stats.damage, Vector3.ZERO, [], target.global_position))
		_hop_start = pos
		_hop_elapsed = 0.0
		_current_index += 1
		if _current_index >= targets.size():
			_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"end_rush"):
		cast.caster.call(&"end_rush", self)
	expired.emit()
	queue_free()
