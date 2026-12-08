class_name RunPosture
extends Node
## T-131: makes the run respond to steering. Watches the body's velocity; every change while
## running kicks a spring (RunPostureSpring) and the body leans along it: banking into a cut,
## plunging into a start or reversal, rearing up on a stop. Visual only: it never touches
## velocity, facing or timing, and the collision capsule stays upright.
##
## T-132 adds two more: the body trails a new heading for a moment, head first and hips last
## (turn follow-through), and the run's lean follows its speed (speed posture).
##
## Child of the CharacterBody3D, like ClothSprings. Attacks, dashes and casts keep their authored
## poses: only changes inside the Move state feed the layer, what lean is left settles through
## them, and the turn lag drops to nothing the tick the run ends, so a strike faces its target on
## its first frame.

@export var model_root: Node3D
@export var profile: RunPostureProfile = preload("res://data/movement/run_posture.tres")

var spring: RunPostureSpring = RunPostureSpring.new()
## Radians the body still trails the heading (about world up).
var turn_lag: float = 0.0
## T-133: stride length as a multiple of the run clip's.
var stride: float = 1.0
## Radians of forward pitch from speed (negative stands the torso up).
var speed_pitch: float = 0.0

var _body: CharacterBody3D
var _skeleton: Skeleton3D
var _modifier: RunPostureModifier
var _previous_velocity: Vector2 = Vector2.ZERO
var _previous_yaw: float = 0.0
var _was_running: bool = false
var _stride_in_run: bool = false
var _on_game_clock: bool = false


func _ready() -> void:
	# After the controller has moved the body this tick, before ClothSprings (100).
	process_physics_priority = 50
	_body = get_parent() as CharacterBody3D
	_follow_game_clock()
	if model_root != null:
		bind_model(model_root)


## T-134: a player runs on its own clock (hit stop, slow motion, the lab's pause, speed and
## substeps), and its animator announces every step of it. Advance from that, so the lean and
## the clips never drift apart. Any other body uses physics time.
func _follow_game_clock() -> void:
	if _body == null:
		return
	for sibling: Node in _body.get_children():
		if sibling is PlayerAnimator:
			(sibling as PlayerAnimator).ticked.connect(advance)
			_on_game_clock = true
			set_physics_process(false)
			return


func on_game_clock() -> bool:
	return _on_game_clock


func bind_model(root: Node3D) -> void:
	if _modifier != null and is_instance_valid(_modifier):
		_modifier.queue_free()
	_modifier = null
	model_root = root
	_skeleton = _find_skeleton(root) if root != null else null
	reset()
	if _skeleton == null:
		return
	_modifier = RunPostureModifier.new()
	_modifier.name = "RunPostureModifier"
	_modifier.profile = profile
	_skeleton.add_child(_modifier)
	# First in line: cloth and grips work from the leaned pose.
	_skeleton.move_child(_modifier, 0)


func reset() -> void:
	spring.reset()
	turn_lag = 0.0
	speed_pitch = 0.0
	stride = 1.0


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
	var forward: Vector2 = _forward()
	var yaw: float = atan2(forward.x, forward.y)
	var running: bool = _is_running()
	if not profile.enabled or _is_dead():
		reset()
	else:
		# The tick a run begins carries the last action's velocity and facing (a dash, a lunge,
		# a strike's aim): skip it.
		if running and _was_running:
			spring.kick(velocity - _previous_velocity, forward, profile)
			_trail_turn(angle_difference(_previous_yaw, yaw))
		spring.step(delta, profile)
		_step_turn(delta, running)
		_step_speed_posture(delta, running, velocity.length())
	_step_stride(delta, velocity.length())
	_previous_velocity = velocity
	_previous_yaw = yaw
	_was_running = running
	if _modifier != null:
		_modifier.profile = profile
		_modifier.lean = spring.lean
		_modifier.turn_lag = turn_lag
		_modifier.stride = stride
		_modifier.speed_lean = forward * speed_pitch
		# The model, not the body: a jump (T-130) lifts the model and leaves the body on the floor,
		# and the hips tip about the point under the feet.
		var feet: Node3D = model_root if model_root != null else _body
		_modifier.ground_y = feet.global_position.y if feet.is_inside_tree() else 0.0


## The heading just turned by `turned` radians: the body stays where it was looking.
func _trail_turn(turned: float) -> void:
	if profile.turn_follow_time <= 0.0 or is_zero_approx(turned):
		return
	var limit: float = deg_to_rad(profile.turn_follow_max_degrees)
	turn_lag = clampf(turn_lag - turned, -limit, limit)


func _step_turn(delta: float, running: bool) -> void:
	if not running or profile.turn_follow_time <= 0.0:
		turn_lag = 0.0
		return
	turn_lag *= exp(-delta / profile.turn_follow_time)
	if absf(turn_lag) < 0.002:
		turn_lag = 0.0


func _step_speed_posture(delta: float, running: bool, speed: float) -> void:
	var target: float = 0.0
	if running and _current_clip() == profile.run_clip:
		var pace: float = speed / maxf(profile.reference_speed, 0.01)
		if pace < 1.0:
			target = -deg_to_rad(profile.slow_upright_degrees) * (1.0 - pace)
		else:
			target = deg_to_rad(minf(profile.fast_lean_degrees * (pace - 1.0), profile.fast_lean_max_degrees))
	var weight: float = 1.0 if profile.speed_posture_time <= 0.0 else 1.0 - exp(-delta / profile.speed_posture_time)
	speed_pitch = lerpf(speed_pitch, target, weight)
	if absf(speed_pitch - target) < 0.0005:
		speed_pitch = target


func _is_running() -> bool:
	var player: PlayerController = _body as PlayerController
	return player == null or player.state == PlayerController.State.MOVE


func _is_dead() -> bool:
	var player: PlayerController = _body as PlayerController
	return player != null and player.state == PlayerController.State.DEAD


## T-133: tell the animator how the stride shares a change of speed, and read back the stride that
## keeps the feet planted at the rate it plays. Off, or out of the run clip: the clip's own stride.
func _step_stride(delta: float, speed: float) -> void:
	var player: PlayerController = _body as PlayerController
	if player == null or player.animator == null:
		stride = 1.0
		return
	var animator: PlayerAnimator = player.animator
	var on: bool = profile.enabled and profile.stride_share > 0.0
	animator.run_stride_share = profile.stride_share if on else 0.0
	animator.run_stride_range = profile.stride_range if on else Vector2.ONE
	var in_run: bool = on and animator.locomotion_clip() == profile.run_clip
	var target: float = animator.run_stride_for(speed) if in_run else 1.0
	# T-134: inside the run the stride eases; entering or leaving it, the legs take the clip's.
	if in_run and _stride_in_run and profile.stride_slew > 0.0:
		stride = move_toward(stride, target, profile.stride_slew * delta)
	else:
		stride = target
	_stride_in_run = in_run


func _current_clip() -> StringName:
	var player: PlayerController = _body as PlayerController
	if player != null and player.animator != null:
		return player.animator.locomotion_clip()
	return profile.run_clip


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


## T-134: one line for the Shader Lab: what the layer is doing this tick.
func readout() -> String:
	var lean: Vector2 = lean_degrees()
	var player: PlayerController = _body as PlayerController
	var rate: float = 1.0
	if player != null and player.animator != null:
		rate = player.animator.run_rate_for(Vector2(player.velocity.x, player.velocity.z).length())
	return "bank %+.1f°  pitch %+.1f°  trail %+.0f°  stride %.2f  rate %.2f" % [
		lean.x, lean.y + rad_to_deg(speed_pitch), rad_to_deg(turn_lag), stride, rate]
