class_name WallShape
extends JutsuShape
## Wall: a barrier placed in front of the caster, perpendicular to the aim. Its body blocks
## movement (world layer). Enemies touching it take the nature's verbs every contact_interval:
## Fire burns, Water shoves them away from the wall, Lightning stuns. Knockback always points away
## from the wall, on the side the enemy is on.
## Rank stats: damage (per contact), size (width), lifetime.

signal expired

@export var distance: float = 2.5
@export var height: float = 2.0
@export var thickness: float = 0.5
## How far past the wall's faces the contact zone reaches.
@export var contact_margin: float = 0.45
@export var contact_interval: float = 0.5
@export var rise_time: float = 0.12

var normal: Vector3 = Vector3.FORWARD
var age: float = 0.0
var _contact: Area3D
var _visual: Node3D
## Enemy instance id -> seconds until it can be hit again.
var _cooldowns: Dictionary[int, float] = {}
var _done: bool = false


## Pure: where the wall stands. -Z faces along the aim, so local X runs across it.
static func placement(origin: Vector3, aim: Vector3, p_distance: float) -> Transform3D:
	var a := Vector3(aim.x, 0.0, aim.z).normalized()
	if a == Vector3.ZERO:
		a = Vector3.FORWARD
	return Transform3D(Basis.looking_at(a, Vector3.UP), origin + a * p_distance)


## Pure: the push direction for a target, away from the wall on its own side.
static func push_direction(wall_position: Vector3, wall_normal: Vector3, target: Vector3) -> Vector3:
	var side := (target - wall_position).dot(wall_normal)
	return wall_normal if side >= 0.0 else -wall_normal


func _ready() -> void:
	normal = flat_aim()
	global_transform = placement(cast.origin, normal, distance)
	_build()


func _build() -> void:
	var size := Vector3(stats.size, height, thickness)
	var body := StaticBody3D.new()
	body.collision_layer = LAYER_WORLD
	body.collision_mask = 0
	var body_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	body_shape.shape = box
	body_shape.position.y = height * 0.5
	body.add_child(body_shape)
	add_child(body)

	_contact = Area3D.new()
	_contact.collision_layer = LAYER_PLAYER_ATTACKS
	_contact.collision_mask = LAYER_ENEMIES
	_contact.monitorable = false
	var contact_shape := CollisionShape3D.new()
	var contact_box := BoxShape3D.new()
	contact_box.size = size + Vector3(contact_margin, 0.0, contact_margin) * 2.0
	contact_shape.shape = contact_box
	contact_shape.position.y = height * 0.5
	_contact.add_child(contact_shape)
	add_child(_contact)

	_visual = Node3D.new()
	var mesh := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	box_mesh.material = effect_material(0.85)
	mesh.mesh = box_mesh
	mesh.position.y = height * 0.5
	_visual.add_child(mesh)
	add_child(_visual)
	if rise_time > 0.0:
		_visual.scale.y = 0.05
		create_tween().tween_property(_visual, "scale:y", 1.0, rise_time)


func _physics_process(delta: float) -> void:
	if _done:
		return
	age += delta
	for id: int in _cooldowns.keys():
		_cooldowns[id] -= delta
		if _cooldowns[id] <= 0.0:
			_cooldowns.erase(id)
	for body in _contact.get_overlapping_bodies():
		if body.is_in_group(&"enemies"):
			try_contact(body)
	if age >= stats.lifetime:
		_done = true
		expired.emit()
		queue_free()


## Hits `body` with the nature's verbs unless it was hit within contact_interval.
## Returns whether it hit.
func try_contact(body: Node3D) -> bool:
	var id := body.get_instance_id()
	if _cooldowns.has(id):
		return false
	_cooldowns[id] = contact_interval
	var push := push_direction(global_position, normal, body.global_position)
	NatureVerbs.deliver(verbs, stats.damage, body, push, cast.caster, 0.0, [], 1.0,
		{Hit.ATTACK_ID: cast.attack_id if cast != null else 0})
	if cast != null and cast.chakra_word != null:
		var word_state := ChakraWordState.new()
		word_state.activate(cast.chakra_word, cast.nature, cast.chakra_word_empowered)
		ChakraWordEffects.on_attack_hit(word_state, stats.damage, body, body.global_position, push, cast.caster, get_parent())
	return true


func is_done() -> bool:
	return _done
