@tool
class_name ThirdPersonCamera
extends PixelCameraController
## Perspective follow/orbit camera. Falls back to the original camera for legacy profiles.

@export var follow_target: Node3D
@export var orbit_input_enabled: bool = true:
	set(value):
		orbit_input_enabled = value
		if not value:
			release_mouse()
@export_range(2.0, 10.0, 0.1) var arm_length: float = 5.0
@export_range(0.5, 2.5, 0.05) var focus_height: float = 1.35
@export_range(35.0, 90.0, 1.0) var perspective_fov: float = 60.0
@export_range(0.001, 0.015, 0.001) var mouse_sensitivity: float = 0.003
@export_range(0.5, 5.0, 0.1) var stick_sensitivity: float = 2.3
@export_range(0.05, 0.4, 0.01) var stick_deadzone: float = 0.18
@export_range(-60.0, 0.0, 1.0) var minimum_pitch: float = -35.0
@export_range(5.0, 75.0, 1.0) var maximum_pitch: float = 60.0
@export_range(0.1, 0.6, 0.01) var collision_radius: float = 0.25
@export_range(1.0, 20.0, 0.5) var arm_return_speed: float = 8.0
@export var orbit_yaw: float = 0.0
@export var orbit_pitch: float = 0.18

var _arm_distance: float = 5.0
var _previous_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_VISIBLE
var _owns_mouse: bool = false
var _capture_click_held: bool = false
var _collision_shape: SphereShape3D


func _ready() -> void:
	_collision_shape = SphereShape3D.new()
	_arm_distance = arm_length
	super._ready()
	# Physics samples orbit before the player reads camera-relative movement.
	process_physics_priority = -10


func _exit_tree() -> void:
	release_mouse()
	super._exit_tree()


func is_third_person_active() -> bool:
	return style_profile != null and style_profile.third_person_enabled


func can_orbit() -> bool:
	if not is_third_person_active() or not orbit_input_enabled or not is_current():
		return false
	if follow_target is PlayerController:
		var player := follow_target as PlayerController
		return player.enable_player_input and not player.menu_blocks_input()
	return true


func capture_mouse() -> void:
	if not can_orbit() or Engine.is_editor_hint():
		return
	if not _owns_mouse:
		_previous_mouse_mode = Input.mouse_mode
		_owns_mouse = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func release_mouse() -> void:
	if _owns_mouse:
		Input.mouse_mode = _previous_mouse_mode
		_owns_mouse = false


func _unhandled_input(event: InputEvent) -> void:
	if not can_orbit():
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		release_mouse()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		capture_mouse()
		_capture_click_held = true
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		apply_mouse_look(event)
		get_viewport().set_input_as_handled()


func rotate_orbit(amount: Vector2) -> void:
	orbit_yaw = wrapf(orbit_yaw - amount.x, -PI, PI)
	orbit_pitch = clampf(orbit_pitch + amount.y, deg_to_rad(minimum_pitch), deg_to_rad(maximum_pitch))


func _physics_process(delta: float) -> void:
	if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_capture_click_held = false
	if Engine.is_editor_hint() or not is_third_person_active():
		return
	if not can_orbit():
		release_mouse()
	elif not Input.is_action_pressed(GameInput.WEAVE_KEY) and not Input.is_action_pressed(GameInput.WIRE):
		var devices: Array[int] = Input.get_connected_joypads()
		if not devices.is_empty():
			var device: int = devices[0]
			if Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) < 0.5:
				var stick := Vector2(Input.get_joy_axis(device, JOY_AXIS_RIGHT_X), Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
				rotate_orbit(WeaveInput.apply_deadzone(stick, stick_deadzone) * stick_sensitivity * delta)
	var anchor: Vector3 = focus_position()
	var offset: Vector3 = orbit_basis().z * arm_length
	var safe_distance: float = unobstructed_distance(anchor, offset)
	_arm_distance = safe_distance if safe_distance < _arm_distance else lerpf(_arm_distance, safe_distance, 1.0 - exp(-arm_return_speed * delta))


func focus_position() -> Vector3:
	if is_instance_valid(follow_target):
		return follow_target.global_position + Vector3.UP * focus_height
	var rig: Node3D = get_logical_rig()
	return rig.global_position if rig != null else Vector3.UP * focus_height


func orbit_basis() -> Basis:
	return Basis.from_euler(Vector3(-orbit_pitch, orbit_yaw, 0.0))


func unobstructed_distance(anchor: Vector3, offset: Vector3) -> float:
	if not is_inside_tree() or offset.is_zero_approx():
		return arm_length
	_collision_shape.radius = collision_radius
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collision_shape
	query.transform.origin = anchor
	query.motion = offset
	query.collision_mask = 1 # Room geometry. Actors and attack hitboxes never shorten the arm.
	if follow_target is CollisionObject3D:
		query.exclude = [(follow_target as CollisionObject3D).get_rid()]
	var result: PackedFloat32Array = get_world_3d().direct_space_state.cast_motion(query)
	return maxf(near * 2.0, offset.length() * result[0])


func update_camera_transform() -> void:
	if not is_third_person_active():
		super.update_camera_transform()
		return
	projection = Camera3D.PROJECTION_PERSPECTIVE
	keep_aspect = Camera3D.KEEP_HEIGHT
	fov = perspective_fov
	near = 0.08
	global_basis = orbit_basis()
	global_position = focus_position() + global_basis.z * _arm_distance
	snap_residual_world = Vector2.ZERO
	snap_residual_pixels = Vector2.ZERO
	if _audio_listener != null:
		_audio_listener.global_position = focus_position()


func is_snap_enabled() -> bool:
	return false if is_third_person_active() else super.is_snap_enabled()


func blocks_primary_click() -> bool:
	return _capture_click_held


## Display-space motion remains consistent across native and low-resolution comparisons.
func apply_mouse_look(event: InputEventMouseMotion) -> void:
	rotate_orbit(event.screen_relative * mouse_sensitivity)
