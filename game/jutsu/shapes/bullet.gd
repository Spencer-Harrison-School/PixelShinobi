class_name BulletShape
extends JutsuShape
## Bullet: a projectile along the aim, nudged toward the nearest enemy inside an aim-assist
## cone. On hitting an enemy it delivers the nature's verbs. On any impact, or at the end of
## its lifetime, it bursts and leaves the nature's ground effect (if any) where it stopped.
## Rank stats: damage, size (radius), speed, lifetime.

signal burst(at: Vector3)

## Half-angle of the aim-assist cone, in degrees.
@export var assist_angle_deg: float = 15.0
@export var assist_range: float = 14.0
## Spawn point relative to the caster.
@export var spawn_height: float = 0.9
@export var spawn_forward: float = 0.6

var direction: Vector3 = Vector3.FORWARD
var age: float = 0.0
var _done: bool = false
var _area: Area3D


## Pure: the aim nudged toward the nearest target inside the cone and range, else the aim.
static func assist_direction(origin: Vector3, aim: Vector3, targets: Array[Vector3],
		angle_deg: float, max_range: float) -> Vector3:
	var flat_aim := Vector3(aim.x, 0.0, aim.z).normalized()
	if flat_aim == Vector3.ZERO:
		flat_aim = Vector3.FORWARD
	var best := flat_aim
	var best_d := INF
	var cos_limit := cos(deg_to_rad(angle_deg))
	for t in targets:
		var to := Vector3(t.x - origin.x, 0.0, t.z - origin.z)
		var d := to.length()
		if d < 0.001 or d > max_range:
			continue
		if flat_aim.dot(to / d) < cos_limit:
			continue
		if d < best_d:
			best_d = d
			best = to / d
	return best


func _ready() -> void:
	var targets: Array[Vector3] = []
	for e in enemies():
		targets.append(e.global_position)
	direction = assist_direction(cast.origin, flat_aim(), targets, assist_angle_deg, assist_range)
	global_position = cast.origin + direction * spawn_forward + Vector3.UP * spawn_height
	_build()


func _build() -> void:
	_area = Area3D.new()
	_area.collision_layer = LAYER_PLAYER_ATTACKS
	_area.collision_mask = LAYER_WORLD | LAYER_ENEMIES
	_area.monitorable = false
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = stats.size
	shape.shape = sphere
	_area.add_child(shape)
	add_child(_area)
	_area.body_entered.connect(_on_body_entered)
	var mesh := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = stats.size
	ball.height = stats.size * 2.0
	ball.material = effect_material()
	mesh.mesh = ball
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)


func _physics_process(delta: float) -> void:
	if _done:
		return
	age += delta
	global_position += direction * stats.speed * delta
	if age >= stats.lifetime:
		_burst()


func _on_body_entered(body: Node3D) -> void:
	if _done:
		return
	_done = true
	if body.is_in_group(&"enemies"):
		NatureVerbs.deliver(verbs, stats.damage, body, direction, cast.caster)
	# Physics callbacks can't add areas; spawn the ground effect after them.
	_burst.call_deferred()


func _burst() -> void:
	_done = true
	var at := Vector3(global_position.x, cast.origin.y, global_position.z)
	if get_parent() != null:
		GroundPatch.spawn(get_parent(), verbs, at, cast.caster)
	burst.emit(at)
	queue_free()


func is_done() -> bool:
	return _done
