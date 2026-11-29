class_name LightingTestController
extends Node
## Drives the isolated Phase 2 artistic lighting test scene:
## toggles Before (StandardMaterial3D + neutral lighting) vs After (StylizedMaterial +
## EnvironmentLightingController), switches 3 key light directions, swaps ramp textures
## at runtime, toggles quantized shadow penumbra, and captures comparison screenshots.

const RAMP_PRESET_PATHS: Array[String] = [
	"res://render/ramps/ramp_cloth_soft.tres",
	"res://render/ramps/ramp_default_warm_cool.tres",
	"res://render/ramps/ramp_stone_crisp.tres",
	"res://render/ramps/ramp_warm_metal.tres",
]

const RAMP_PRESET_NAMES: Array[String] = [
	"Cloth Soft",
	"Default Warm-Cool",
	"Stone Crisp",
	"Warm Metal",
]

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var lighting_controller: EnvironmentLightingController
@export var camera_rig: Node3D
@export var geometry_root: Node3D
@export var hud_label: Label
@export var swappable_target_mesh: MeshInstance3D
@export var edge_pass: EdgePass
@export var fireflies: PixelFireflies
@export_range(0, 8, 1) var local_light_falloff_bands: int = 4

@export_group("Panning")
@export var auto_pan_enabled: bool = false
@export var pan_speed: float = 0.45
@export var pan_amplitude: Vector2 = Vector2(2.4, 1.5)

var _stylized_mode: bool = true
var _edges_enabled: bool = true
var _fireflies_enabled: bool = true
var _firefly_lights_enabled: bool = true
var _light_preset_index: int = 0
var _ramp_preset_index: int = 0
var _pan_time: float = 0.0
var _capture_dir: String = ""
var _capture_started: bool = false

var _light_presets: Array[Dictionary] = [
	{"name": "1: Front-Left Afternoon", "yaw": -35.0, "pitch": 48.0},
	{"name": "2: Low Side-Right", "yaw": 62.0, "pitch": 30.0},
	{"name": "3: Back-Rim Key", "yaw": -145.0, "pitch": 52.0},
]

var _stylized_materials: Dictionary = {}
var _baseline_materials: Dictionary = {}
var _loaded_ramps: Array[Texture2D] = []


func _ready() -> void:
	_parse_cli_args()
	_isolate_profile()
	_cache_materials()
	_load_ramps()
	_apply_light_preset(0)
	_apply_render_mode(true)
	_update_camera_rig()
	if render_controller != null:
		render_controller.display_scale_changed.connect(_on_display_scale_changed)
	_update_hud()
	if not _capture_dir.is_empty():
		auto_pan_enabled = false
		call_deferred("_run_capture_sequence")


func _isolate_profile() -> void:
	var base: VisualStyleProfile = _get_profile()
	if base == null:
		return
	var dup: VisualStyleProfile = base.duplicate() as VisualStyleProfile
	dup.local_light_falloff_bands = local_light_falloff_bands
	if render_controller != null:
		render_controller.style_profile = dup
	if camera_controller != null:
		camera_controller.style_profile = dup
	if lighting_controller != null:
		lighting_controller.style_profile = dup
	if edge_pass != null:
		edge_pass.style_profile = dup
	_edges_enabled = dup.edges_enabled
	dup.changed.connect(_sync_fireflies)


func _process(delta: float) -> void:
	if auto_pan_enabled:
		_pan_time += delta
		_update_camera_rig()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	var profile: VisualStyleProfile = _get_profile()
	match key_event.keycode:
		KEY_B:
			_apply_render_mode(not _stylized_mode)
		KEY_1:
			_apply_light_preset(0)
		KEY_2:
			_apply_light_preset(1)
		KEY_3:
			_apply_light_preset(2)
		KEY_P:
			if profile != null:
				profile.quantize_shadow_penumbra = not profile.quantize_shadow_penumbra
		KEY_E:
			_edges_enabled = not _edges_enabled
			_sync_edges()
		KEY_F:
			_fireflies_enabled = not _fireflies_enabled
			_sync_fireflies()
		KEY_L:
			_firefly_lights_enabled = not _firefly_lights_enabled
			_sync_fireflies()
		KEY_C:
			if profile != null:
				profile.camera_subpixel_enabled = not profile.camera_subpixel_enabled
		KEY_Q:
			if profile != null:
				profile.quantized_lighting_enabled = not profile.quantized_lighting_enabled
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT:
			if profile != null:
				profile.direct_light_bands += 1 if key_event.keycode == KEY_BRACKETRIGHT else -1
		KEY_T:
			_cycle_swappable_ramp()
		KEY_SPACE:
			auto_pan_enabled = not auto_pan_enabled
		KEY_S:
			if profile != null:
				profile.camera_snap_enabled = not profile.camera_snap_enabled
		KEY_R:
			_pan_time = 0.0
			_update_camera_rig()
		_:
			return
	if not _stylized_mode:
		_apply_baseline_environment()
	_update_hud()


func _get_profile() -> VisualStyleProfile:
	if lighting_controller != null and lighting_controller.style_profile != null:
		return lighting_controller.style_profile
	if render_controller != null:
		return render_controller.style_profile
	return null


func _cache_materials() -> void:
	_stylized_materials.clear()
	_baseline_materials.clear()
	var root: Node = geometry_root if geometry_root != null else self
	_cache_materials_recursive(root)


func _cache_materials_recursive(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.material_override is StylizedMaterial:
			var sm: StylizedMaterial = mi.material_override as StylizedMaterial
			_stylized_materials[mi] = sm
			_baseline_materials[mi] = _make_baseline_standard_material(sm)
	for child: Node in node.get_children():
		_cache_materials_recursive(child)


func _make_baseline_standard_material(sm: StylizedMaterial) -> StandardMaterial3D:
	var std := StandardMaterial3D.new()
	std.albedo_color = sm.base_color
	std.roughness = sm.roughness
	std.metallic = sm.metallic
	if sm.emission_intensity > 0.0:
		std.emission_enabled = true
		std.emission = sm.emission_color
		std.emission_energy_multiplier = sm.emission_intensity
	return std


func _load_ramps() -> void:
	_loaded_ramps.clear()
	for path: String in RAMP_PRESET_PATHS:
		if ResourceLoader.exists(path):
			_loaded_ramps.append(load(path) as Texture2D)


func _cycle_swappable_ramp() -> void:
	if _loaded_ramps.is_empty() or swappable_target_mesh == null:
		return
	var mat: Material = _stylized_materials.get(swappable_target_mesh, swappable_target_mesh.material_override)
	if not (mat is StylizedMaterial):
		return
	_ramp_preset_index = (_ramp_preset_index + 1) % _loaded_ramps.size()
	(mat as StylizedMaterial).ramp_texture = _loaded_ramps[_ramp_preset_index]


func _apply_light_preset(index: int) -> void:
	_light_preset_index = clampi(index, 0, _light_presets.size() - 1)
	var preset: Dictionary = _light_presets[_light_preset_index]
	if lighting_controller != null:
		lighting_controller.set_key_light_direction(
			float(preset["yaw"]),
			float(preset["pitch"])
		)
	if not _stylized_mode:
		_apply_baseline_environment()


func _apply_render_mode(stylized: bool) -> void:
	_stylized_mode = stylized
	_sync_edges()
	_sync_fireflies()
	for mi_variant: Variant in _stylized_materials.keys():
		var mi: MeshInstance3D = mi_variant as MeshInstance3D
		if not is_instance_valid(mi):
			continue
		mi.material_override = _stylized_materials[mi] if stylized else _baseline_materials[mi]

	if stylized:
		if lighting_controller != null:
			lighting_controller.apply_profile()
	else:
		_apply_baseline_environment()


func _sync_edges() -> void:
	var profile: VisualStyleProfile = _get_profile()
	if profile != null:
		profile.edges_enabled = _stylized_mode and _edges_enabled


func _sync_fireflies() -> void:
	if fireflies == null:
		return
	var profile: VisualStyleProfile = _get_profile()
	fireflies.visible = _stylized_mode and _fireflies_enabled
	fireflies.local_lighting_enabled = _firefly_lights_enabled and (profile == null or profile.local_lights_enabled)


func _apply_baseline_environment() -> void:
	if lighting_controller == null:
		return
	if lighting_controller.key_light != null:
		lighting_controller.key_light.light_color = Color(1.0, 1.0, 1.0, 1.0)
		lighting_controller.key_light.light_energy = 1.35
		lighting_controller.key_light.shadow_blur = 1.0
	if lighting_controller.world_environment != null and lighting_controller.world_environment.environment != null:
		var env: Environment = lighting_controller.world_environment.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.35, 0.35, 0.38, 1.0)
		env.ambient_light_energy = 0.25


func _update_camera_rig() -> void:
	if camera_rig == null:
		return
	var offset_x: float = sin(_pan_time * pan_speed) * pan_amplitude.x
	var offset_z: float = sin(_pan_time * pan_speed * 0.7) * pan_amplitude.y
	camera_rig.global_position = Vector3(offset_x, 0.0, offset_z)


func _update_hud() -> void:
	if hud_label == null or _get_profile() == null:
		return
	var profile: VisualStyleProfile = _get_profile()
	var preset: Dictionary = _light_presets[_light_preset_index]
	var mode: String = "Stylized" if _stylized_mode else "Baseline"
	var ramp: String = RAMP_PRESET_NAMES[_ramp_preset_index]
	var bands: String = str(profile.direct_light_bands + 1) if profile.quantized_lighting_enabled else "smooth"
	var camera_mode: String = "Unsnap"
	if profile.camera_snap_enabled:
		camera_mode = "Snap"
		if profile.camera_subpixel_enabled and render_controller != null and render_controller.current_integer_scale > 1:
			camera_mode = "Subpixel"
	hud_label.text = (
		"%s | %s | %s bands | %s\n" % [mode, preset["name"], bands, camera_mode]
		+ "B Compare   1–3 Key   Q Bands   [ / ] Count   P Penumbra   T %s\n" % ramp
		+ "E Edges   F Fireflies   L Spill   Space Pan   C Subpixel   S Snap"
	)


func _on_display_scale_changed(_scale: int, _display_size: Vector2) -> void:
	_update_hud()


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
	if profile == null or render_controller == null or lighting_controller == null:
		push_error("LightingTestController: Missing profile or controllers for capture.")
		get_tree().quit(1)
		return

	await get_tree().process_frame
	await get_tree().process_frame

	# Capture Before vs After under all 3 light directions.
	for i: int in range(_light_presets.size()):
		_apply_light_preset(i)
		for stylized: bool in [false, true]:
			_apply_render_mode(stylized)
			_update_hud()
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw

			var tag: String = "after" if stylized else "before"
			var vp_img: Image = render_controller.get_world_viewport().get_texture().get_image()
			vp_img.save_png(abs_dir.path_join("light_%d_%s_viewport.png" % [i + 1, tag]))
			var win_img: Image = get_tree().root.get_texture().get_image()
			win_img.save_png(abs_dir.path_join("light_%d_%s_window.png" % [i + 1, tag]))

	# Verify runtime penumbra quantization toggle on Light 2 (long cast shadows).
	_apply_light_preset(1)
	_apply_render_mode(true)
	profile.quantize_shadow_penumbra = false
	_update_hud()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	render_controller.get_world_viewport().get_texture().get_image().save_png(
		abs_dir.path_join("penumbra_smooth_viewport.png")
	)

	profile.quantize_shadow_penumbra = true
	profile.shadow_penumbra_bands = 2
	_update_hud()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	render_controller.get_world_viewport().get_texture().get_image().save_png(
		abs_dir.path_join("penumbra_2band_viewport.png")
	)

	# Restore 3-band default and benchmark the passes in isolation at the same framing.
	profile.shadow_penumbra_bands = 3
	await _measure_effects()
	await _capture_firefly_spill(abs_dir)
	await _capture_subpixel_pan(abs_dir)
	print("LightingTestController: Capture complete in ", abs_dir)
	get_tree().quit(0)

func _measure_effects() -> void:
	var profile: VisualStyleProfile = _get_profile()
	var viewport_rid: RID = render_controller.get_world_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport_rid, true)
	_firefly_lights_enabled = false
	for state: Vector3i in [Vector3i.ZERO, Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 1, 1), Vector3i.ZERO]:
		profile.edges_enabled = state.x == 1
		_fireflies_enabled = state.y == 1
		_firefly_lights_enabled = state.z == 1
		_sync_fireflies()
		var timings: Array[float] = []
		for frame: int in range(80):
			await RenderingServer.frame_post_draw
			if frame >= 20:
				timings.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport_rid))
		timings.sort()
		print("Lighting viewport GPU ms (edges, fireflies, spill) ", state, ": %.3f" % timings[timings.size() >> 1])
	RenderingServer.viewport_set_measure_render_time(viewport_rid, false)
	_edges_enabled = true
	_fireflies_enabled = true
	_firefly_lights_enabled = true
	_sync_edges()
	_sync_fireflies()


func _capture_firefly_spill(abs_dir: String) -> void:
	if fireflies == null:
		return
	# Keep the core and halo fixed in both images so the difference shows surface lighting.
	await RenderingServer.frame_post_draw
	fireflies.set_process(false)
	for enabled: bool in [false, true]:
		_firefly_lights_enabled = enabled
		_sync_fireflies()
		for frame: int in range(8):
			await RenderingServer.frame_post_draw
		var suffix: String = "on" if enabled else "off"
		get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("firefly_spill_%s.png" % suffix))
	fireflies.set_process(true)


func _capture_subpixel_pan(abs_dir: String) -> void:
	if camera_controller == null or camera_rig == null:
		return
	var window: Window = get_tree().root
	var frame: Vector2i = render_controller.get_internal_resolution()
	window.size = frame * 2
	await RenderingServer.frame_post_draw
	var start: Vector3 = camera_rig.global_position
	var pan_basis: Basis = camera_controller.global_basis
	var pixel_size: float = camera_controller.get_pixel_size()
	for step: int in range(9):
		var offset: float = pixel_size * 0.30 * float(step)
		camera_rig.global_position = start + (pan_basis.x + pan_basis.y) * offset
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		window.get_texture().get_image().save_png(abs_dir.path_join("subpixel_%02d.png" % step))

	# A smaller window takes the fractional-fit path and keeps the full frame.
	window.size = frame - Vector2i(80, 40)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	print("Lighting resize viewport: ", render_controller.get_world_viewport().size, " display: ", render_controller.current_display_size)
	window.get_texture().get_image().save_png(abs_dir.path_join("resize_window.png"))
