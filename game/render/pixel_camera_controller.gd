@tool
class_name PixelCameraController
extends Camera3D
## Snapped orthographic render camera that tracks a separate logical CameraRig.
## Never mutates the logical rig or simulation positions.

signal zoom_step_changed(step_index: int, new_ortho_size: float)

@export var style_profile: VisualStyleProfile:
	set(value):
		if style_profile == value:
			return
		if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
			style_profile.changed.disconnect(_on_style_profile_changed)
		style_profile = value
		if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
			style_profile.changed.connect(_on_style_profile_changed)
		_sync_zoom_step_from_profile()
		if is_inside_tree():
			update_camera_transform()

@export var camera_rig: Node3D
@export_range(0.0, 200.0, 0.5) var follow_offset_distance: float = 25.0
@export_range(30.0, 45.0, 0.5, "suffix:deg") var fallback_pitch_degrees: float = 40.0
@export_range(2.0, 100.0, 0.5) var fallback_ortho_size: float = 18.0
@export var fallback_snap_enabled: bool = true
@export_range(36, 2160, 1) var fallback_viewport_height: int = 360

var current_pixel_size: float = 0.05
var current_zoom_step: int = 1
var snap_residual_world: Vector2 = Vector2.ZERO
var snap_residual_pixels: Vector2 = Vector2.ZERO
var _presentation_frame_height: int = 0
var _presentation_padding: int = 0
var _audio_listener: AudioListener3D


func _ready() -> void:
	# Run after gameplay movement so the render camera never lags a frame behind CameraRig.
	process_priority = 100
	# Decouple transform even when nested beneath CameraRig so logical positions stay untouched.
	top_level = true
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	if not Engine.is_editor_hint():
		# Orthographic camera distance is a rendering choice. Listen at its focus so
		# nearby combat stays audible instead of falling beyond 3D sound ranges.
		_audio_listener = AudioListener3D.new()
		_audio_listener.name = "CombatAudioListener"
		add_child(_audio_listener)
		_audio_listener.make_current()
	if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.connect(_on_style_profile_changed)
	_sync_zoom_step_from_profile()
	update_camera_transform()


func _exit_tree() -> void:
	if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.disconnect(_on_style_profile_changed)


func _process(_delta: float) -> void:
	update_camera_transform()


func get_logical_rig() -> Node3D:
	if camera_rig != null and is_instance_valid(camera_rig):
		return camera_rig
	var parent_node: Node = get_parent()
	if parent_node is Node3D:
		return parent_node as Node3D
	return null


func set_presentation_frame(frame_height: int, padding: int) -> void:
	if frame_height == _presentation_frame_height and padding == _presentation_padding:
		return
	_presentation_frame_height = frame_height
	_presentation_padding = padding
	update_camera_transform()


func get_effective_viewport_height() -> int:
	if _presentation_frame_height > 0:
		return _presentation_frame_height
	if style_profile != null and not style_profile.native_resolution_enabled:
		return maxi(1, style_profile.internal_resolution.y)
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var vp_height: int = int(vp.get_visible_rect().size.y)
			if vp_height > 0:
				return vp_height
	return maxi(1, fallback_viewport_height)


func get_pixel_size() -> float:
	var target_ortho: float = style_profile.ortho_size if style_profile != null else fallback_ortho_size
	return maxf(0.1, target_ortho) / float(get_effective_viewport_height())


func is_snap_enabled() -> bool:
	if style_profile != null:
		return style_profile.camera_snap_enabled and not style_profile.native_resolution_enabled
	return fallback_snap_enabled


func set_zoom_step(step_index: int) -> void:
	if style_profile == null or style_profile.ortho_zoom_steps.is_empty():
		return
	var clamped_index: int = clampi(step_index, 0, style_profile.ortho_zoom_steps.size() - 1)
	current_zoom_step = clamped_index
	var target_size: float = style_profile.ortho_zoom_steps[clamped_index]
	style_profile.ortho_size = target_size
	zoom_step_changed.emit(current_zoom_step, target_size)


func zoom_in() -> void:
	set_zoom_step(current_zoom_step - 1)


func zoom_out() -> void:
	set_zoom_step(current_zoom_step + 1)


func update_camera_transform() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	keep_aspect = Camera3D.KEEP_HEIGHT
	if _audio_listener != null:
		_audio_listener.position = Vector3(0.0, 0.0, -follow_offset_distance)

	var pitch_deg: float = style_profile.camera_pitch_degrees if style_profile != null else fallback_pitch_degrees
	var pixel_size: float = get_pixel_size()
	var render_height: int = get_effective_viewport_height() + 2 * _presentation_padding
	size = pixel_size * float(render_height)
	current_pixel_size = pixel_size

	# Fixed pitch, zero yaw and roll (no camera rotation in v1).
	var fixed_basis: Basis = Basis.from_euler(Vector3(deg_to_rad(-clampf(pitch_deg, 30.0, 45.0)), 0.0, 0.0))
	global_basis = fixed_basis

	var rig: Node3D = get_logical_rig()
	if rig == null:
		snap_residual_world = Vector2.ZERO
		snap_residual_pixels = Vector2.ZERO
		return

	var base_pos: Vector3 = rig.global_position + fixed_basis.z * follow_offset_distance

	if not is_snap_enabled() or pixel_size <= 0.0:
		global_position = base_pos
		snap_residual_world = Vector2.ZERO
		snap_residual_pixels = Vector2.ZERO
		return

	var cam_right: Vector3 = fixed_basis.x
	var cam_up: Vector3 = fixed_basis.y
	var x_proj: float = base_pos.dot(cam_right)
	var y_proj: float = base_pos.dot(cam_up)

	var snapped_x: float = roundf(x_proj / pixel_size) * pixel_size
	var snapped_y: float = roundf(y_proj / pixel_size) * pixel_size

	var delta_x: float = snapped_x - x_proj
	var delta_y: float = snapped_y - y_proj

	global_position = base_pos + cam_right * delta_x + cam_up * delta_y
	snap_residual_world = Vector2(x_proj - snapped_x, y_proj - snapped_y)
	snap_residual_pixels = snap_residual_world / pixel_size


func _sync_zoom_step_from_profile() -> void:
	if style_profile == null or style_profile.ortho_zoom_steps.is_empty():
		return
	var best_index: int = 0
	var best_dist: float = INF
	for i: int in range(style_profile.ortho_zoom_steps.size()):
		var dist: float = absf(style_profile.ortho_zoom_steps[i] - style_profile.ortho_size)
		if dist < best_dist:
			best_dist = dist
			best_index = i
	current_zoom_step = best_index


func _on_style_profile_changed() -> void:
	_sync_zoom_step_from_profile()
	if is_inside_tree():
		update_camera_transform()
