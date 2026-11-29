class_name RenderTestController
extends Node3D
## Drives the isolated Phase 1 render test scene: pans the logical CameraRig smoothly,
## exposes runtime toggles for resolution/snapping/zoom, updates the native-res HUD,
## and supports headless/windowed comparison screenshot capture via CLI user args.

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var edge_pass: EdgePass
@export var lighting_controller: EnvironmentLightingController
@export var camera_rig: Node3D
@export var hud_label: Label

@export_group("Panning")
@export var auto_pan_enabled: bool = true
@export var pan_speed: float = 0.55
@export var pan_amplitude: Vector2 = Vector2(3.5, 2.2)

@export_group("Resolution Presets")
@export var resolution_presets: Array[Vector2i] = [
	Vector2i(320, 180),
	Vector2i(480, 270),
	Vector2i(640, 360),
]

var _pan_time: float = 0.0
var _capture_dir: String = ""
var _capture_started: bool = false


func _ready() -> void:
	_parse_cli_args()
	_isolate_profile()
	_update_camera_rig_position()
	_update_hud()
	if not _capture_dir.is_empty():
		auto_pan_enabled = false
		call_deferred("_run_capture_sequence")


func _isolate_profile() -> void:
	var base: VisualStyleProfile = _get_profile()
	if base == null:
		return
	var dup: VisualStyleProfile = base.duplicate() as VisualStyleProfile
	if render_controller != null:
		render_controller.style_profile = dup
	if camera_controller != null:
		camera_controller.style_profile = dup
	if edge_pass != null:
		edge_pass.style_profile = dup
	if lighting_controller != null:
		lighting_controller.style_profile = dup


func _process(delta: float) -> void:
	if auto_pan_enabled:
		_pan_time += delta
		_update_camera_rig_position()
	if camera_controller != null:
		camera_controller.update_camera_transform()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	var profile: VisualStyleProfile = _get_profile()
	match key_event.keycode:
		KEY_SPACE:
			auto_pan_enabled = not auto_pan_enabled
		KEY_S:
			if profile != null:
				profile.camera_snap_enabled = not profile.camera_snap_enabled
		KEY_1:
			_apply_resolution_preset(0)
		KEY_2:
			_apply_resolution_preset(1)
		KEY_3:
			_apply_resolution_preset(2)
		KEY_Z:
			if camera_controller != null:
				camera_controller.zoom_in()
		KEY_X:
			if camera_controller != null:
				camera_controller.zoom_out()
		KEY_R:
			_pan_time = 0.0
			_update_camera_rig_position()
		KEY_I:
			if profile != null:
				profile.integer_scaling = not profile.integer_scaling


func _apply_resolution_preset(index: int) -> void:
	if index < 0 or index >= resolution_presets.size():
		return
	if render_controller != null:
		render_controller.set_internal_resolution(resolution_presets[index])


func _get_profile() -> VisualStyleProfile:
	if render_controller != null and render_controller.style_profile != null:
		return render_controller.style_profile
	if camera_controller != null:
		return camera_controller.style_profile
	return null


func _update_camera_rig_position() -> void:
	if camera_rig == null:
		return
	# Smooth unquantized logical motion; PixelCameraController snaps only the render camera.
	var offset_x: float = sin(_pan_time * pan_speed) * pan_amplitude.x
	var offset_z: float = sin(_pan_time * pan_speed * 0.7) * cos(_pan_time * pan_speed * 0.35) * pan_amplitude.y
	camera_rig.global_position = Vector3(offset_x, 0.0, offset_z)


func _update_hud() -> void:
	if hud_label == null:
		return
	var profile: VisualStyleProfile = _get_profile()
	var res: Vector2i = render_controller.get_internal_resolution() if render_controller != null else Vector2i(640, 360)
	var scale_factor: int = render_controller.current_integer_scale if render_controller != null else 1
	var disp_size: Vector2 = render_controller.current_display_size if render_controller != null else Vector2(res)
	var snap_on: bool = camera_controller.is_snap_enabled() if camera_controller != null else true
	var pixel_size: float = camera_controller.current_pixel_size if camera_controller != null else 0.0
	var ortho: float = camera_controller.size if camera_controller != null else 18.0
	var rig_pos: Vector3 = camera_rig.global_position if camera_rig != null else Vector3.ZERO
	var cam_pos: Vector3 = camera_controller.global_position if camera_controller != null else Vector3.ZERO
	var residual: Vector2 = camera_controller.snap_residual_pixels if camera_controller != null else Vector2.ZERO
	var int_scale_str: String = "ON" if (profile == null or profile.integer_scaling) else "OFF"

	hud_label.text = (
		"Render Phase 1: Foundation (Native Resolution UI)\n"
		+ "Internal Res: %dx%d | Integer Scale (%s): %dx (%dx%d)\n" % [
			res.x, res.y, int_scale_str, scale_factor, int(disp_size.x), int(disp_size.y)
		]
		+ "Camera Snap: %s | Ortho: %.1f | Pixel Size: %.4f u | Residual: (%.2f, %.2f) px\n" % [
			"ON" if snap_on else "OFF", ortho, pixel_size, residual.x, residual.y
		]
		+ "Logical Rig: (%.3f, %.3f, %.3f) | Snapped Cam: (%.3f, %.3f, %.3f)\n" % [
			rig_pos.x, rig_pos.y, rig_pos.z, cam_pos.x, cam_pos.y, cam_pos.z
		]
		+ "[Space] Pan (%s)  [S] Snap  [1/2/3] Res  [Z/X] Zoom  [I] IntScale  [R] Reset" % [
			"RUNNING" if auto_pan_enabled else "PAUSED"
		]
	)


func _parse_cli_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=").strip_edges()


func _run_capture_sequence() -> void:
	if _capture_started or _capture_dir.is_empty():
		return
	_capture_started = true

	var abs_dir: String = ProjectSettings.globalize_path(_capture_dir) if _capture_dir.begins_with("res://") else _capture_dir
	DirAccess.make_dir_recursive_absolute(abs_dir)

	var profile: VisualStyleProfile = _get_profile()
	if profile == null or render_controller == null or camera_controller == null:
		push_error("RenderTestController: Missing profile or controllers for capture.")
		get_tree().quit(1)
		return

	# Allow initial frames to settle.
	await get_tree().process_frame
	await get_tree().process_frame

	if lighting_controller != null and lighting_controller.firefly_field != null:
		lighting_controller.firefly_field.set_process(false)

	# Capture unsnapped, snapped, and compensated motion from identical camera positions.
	var pixel_size: float = camera_controller.get_pixel_size()
	var step_offsets: Array[Vector3] = [
		Vector3(0.0, 0.0, 0.0),
		Vector3(pixel_size * 0.37, 0.0, pixel_size * 0.29),
		Vector3(pixel_size * 1.41, 0.0, pixel_size * 0.83),
		Vector3(pixel_size * 2.63, 0.0, pixel_size * 1.57),
	]

	for tag: String in ["snap_off", "snap_on", "subpixel"]:
		profile.camera_snap_enabled = tag != "snap_off"
		profile.camera_subpixel_enabled = tag == "subpixel"
		for i: int in range(step_offsets.size()):
			camera_rig.global_position = step_offsets[i]
			camera_controller.update_camera_transform()
			_update_hud()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw

			var vp_img: Image = render_controller.capture_world_frame()
			vp_img.save_png(abs_dir.path_join("%s_frame_%02d_viewport.png" % [tag, i]))

			if i == 0 or tag == "subpixel":
				var root_img: Image = get_tree().root.get_texture().get_image()
				var filename: String = "%s_full_window.png" % tag if i == 0 else "%s_frame_%02d_window.png" % [tag, i]
				root_img.save_png(abs_dir.path_join(filename))

	# Also verify runtime resolution switching.
	profile.camera_snap_enabled = true
	camera_rig.global_position = Vector3.ZERO
	render_controller.set_internal_resolution(Vector2i(320, 180))
	camera_controller.update_camera_transform()
	_update_hud()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("res_320x180_window.png"))

	# Restore baseline 640x360.
	render_controller.set_internal_resolution(Vector2i(640, 360))
	camera_controller.update_camera_transform()
	_update_hud()
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("res_640x360_window.png"))

	print("RenderTestController: Capture complete in ", abs_dir)
	get_tree().quit(0)
