class_name RunPosture
extends Node
## T-131: makes the run respond to steering. Watches the body's velocity; every change while
## running kicks a spring (RunPostureSpring) and the body leans along it: banking into a cut,
## plunging into a start or reversal, rearing up on a stop. Visual only: it never touches
## velocity, facing or timing, and the collision capsule stays upright.
##
## Child of the CharacterBody3D, like ClothSprings. Attacks, dashes and casts keep their authored
## poses: only changes of velocity inside the Move state kick the spring, and what lean is left
## settles through them.

@export var model_root: Node3D
@export var profile: RunPostureProfile = preload("res://data/movement/run_posture.tres")

var spring: RunPostureSpring = RunPostureSpring.new()

var _body: CharacterBody3D
var _skeleton: Skeleton3D
var _modifier: RunPostureModifier
var _previous_velocity: Vector2 = Vector2.ZERO
var _was_running: bool = false


func _ready() -> void:
	# After the controller has moved the body this tick, before ClothSprings (100).
	process_physics_priority = 50
	_body = get_parent() as CharacterBody3D
	if model_root != null:
		bind_model(model_root)


func bind_model(root: Node3D) -> void:
	if _modifier != null and is_instance_valid(_modifier):
		_modifier.queue_free()
	_modifier = null
	model_root = root
	_skeleton = _find_skeleton(root) if root != null else null
	spring.reset()
	if _skeleton == null:
		return
	_modifier = RunPostureModifier.new()
	_modifier.name = "RunPostureModifier"
	_modifier.profile = profile
	_skeleton.add_child(_modifier)
	# First in line: cloth and grips work from the leaned pose.
	_skeleton.move_child(_modifier, 0)


func modifier() -> RunPostureModifier:
	return _modifier


## The lean now, in degrees: x is the bank (positive to the character's right), y the pitch
## (positive forward). For the lab readout and tests.
func lean_degrees() -> Vector2:
	var forward: Vector2 = _forward()
	if forward.is_zero_approx():
		return Vector2.ZERO
	var right: Vector2 = Vector2(-forward.y, forward.x)
	return Vector2(rad_to_deg(spring.lean.dot(right)), rad_to_deg(spring.lean.dot(forward)))


func _physics_process(delta: float) -> void:
	advance(delta)


## One tick. Public so tests and lab substeps can drive it.
func advance(delta: float) -> void:
	if _body == null or profile == null:
		return
	var velocity: Vector2 = Vector2(_body.velocity.x, _body.velocity.z)
	var running: bool = _is_running()
	if not profile.enabled or _is_dead():
		spring.reset()
	else:
		# The tick a run begins carries the last action's velocity (a dash, a lunge): skip it.
		if running and _was_running:
			spring.kick(velocity - _previous_velocity, _forward(), profile)
		spring.step(delta, profile)
	_previous_velocity = velocity
	_was_running = running
	if _modifier != null:
		_modifier.profile = profile
		_modifier.lean = spring.lean
		_modifier.ground_y = _body.global_position.y if _body.is_inside_tree() else 0.0


func _is_running() -> bool:
	var player: PlayerController = _body as PlayerController
	return player == null or player.state == PlayerController.State.MOVE


func _is_dead() -> bool:
	var player: PlayerController = _body as PlayerController
	return player != null and player.state == PlayerController.State.DEAD


func _forward() -> Vector2:
	var player: PlayerController = _body as PlayerController
	if player != null and not player.facing.is_zero_approx():
		return Vector2(player.facing.x, player.facing.z).normalized()
	var velocity: Vector2 = Vector2(_body.velocity.x, _body.velocity.z) if _body != null else Vector2.ZERO
	return velocity.normalized() if not velocity.is_zero_approx() else Vector2.ZERO


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null
