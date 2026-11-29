class_name ShinobiRenderTestController
extends Node3D
## Drives the T-019 Shinobi Mage render pipeline & nature-color showcase:
## runs at the 35° fixed orthographic camera, swaps Tide / Ember / Spark at runtime on the
## same shinobi_mage.glb model via ShinobiNatureRenderer, updates a chakra effect orb from
## Nature.effect_color, toggles Before/After and 320x180 / 640x360, and supports CLI capture.

const SHINOBI_MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")
const NATURE_PATHS: Array[String] = [
	"res://data/natures/tide.tres",
	"res://data/natures/ember.tres",
	"res://data/natures/spark.tres",
]

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var lighting_controller: EnvironmentLightingController
@export var edge_pass: EdgePass
@export var nature_renderer: ShinobiNatureRenderer
@export var camera_rig: Node3D
@export var shinobi_anchor: Node3D
@export var effect_orb_mesh: MeshInstance3D
@export var effect_orb_light: OmniLight3D
@export var hud_label: Label

@export_group("Preview")
@export var turntable_enabled: bool = false
@export var turntable_speed_deg: float = 28.0

var _natures: Array[Nature] = []
var _nature_index: int = 0
var _stylized_mode: bool = true
var _use_320: bool = false
var _profile_instance: VisualStyleProfile
var _shinobi_model: Node3D
var _orb_stylized_mat: StylizedMaterial
var _orb_baseline_mat: StandardMaterial3D
var _capture_dir: String = ""
var _capture_started: bool = false


func _ready() -> void:
	_parse_cli_args()
	_setup_profile_35deg()
	_load_natures()
	_spawn_shinobi()
	_setup_effect_orb()

	if nature_renderer != null and not nature_renderer.nature_applied.is_connected(_on_nature_applied):
		nature_renderer.nature_applied.connect(_on_nature_applied)

	_apply_nature_index(0)
	_apply_pipeline_mode(true)
	_apply_resolution(false)
	_update_hud()

	if not _capture_dir.is_empty():
		turntable_enabled = false
		call_deferred("_run_capture_sequence")


func _process(delta: float) -> void:
	if turntable_enabled and _shinobi_model != null:
		_shinobi_model.rotation_degrees.y += turntable_speed_deg * delta
	if camera_controller != null:
		camera_controller.update_camera_transform()
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	match key_event.keycode:
		KEY_1:
			_apply_nature_index(0)
		KEY_2:
			_apply_nature_index(1)
		KEY_3:
			_apply_nature_index(2)
		KEY_B:
			_apply_pipeline_mode(not _stylized_mode)
		KEY_R:
			_apply_resolution(not _use_320)
		KEY_SPACE:
			turntable_enabled = not turntable_enabled


func _setup_profile_35deg() -> void:
	var base: VisualStyleProfile = render_controller.style_profile if render_controller != null else null
	if base != null:
		_profile_instance = base.duplicate() as VisualStyleProfile
	else:
		_profile_instance = VisualStyleProfile.new()

	# Spec camera for T-019: 35° fixed pitch, close framing for character + trim/eyes readability.
	_profile_instance.camera_pitch_degrees = 35.0
	_profile_instance.ortho_size = 4.6
	_profile_instance.ortho_zoom_steps = [3.6, 4.6, 12.0, 18.0]
	_profile_instance.internal_resolution = Vector2i(640, 360)
	_profile_instance.ao_strength = 0.16

	if render_controller != null:
		render_controller.style_profile = _profile_instance
	if camera_controller != null:
		camera_controller.style_profile = _profile_instance
	if lighting_controller != null:
		lighting_controller.style_profile = _profile_instance
	if edge_pass != null:
		edge_pass.style_profile = _profile_instance
	if nature_renderer != null:
		nature_renderer.style_profile = _profile_instance


func _load_natures() -> void:
	_natures.clear()
	for path: String in NATURE_PATHS:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Nature:
				_natures.append(res as Nature)


func _spawn_shinobi() -> void:
	if shinobi_anchor == null:
		return
	_shinobi_model = SHINOBI_MODEL.instantiate() as Node3D
	_shinobi_model.name = "ShinobiMage"
	_shinobi_model.rotation_degrees.y = -25.0
	shinobi_anchor.add_child(_shinobi_model)
	if nature_renderer != null:
		nature_renderer.bind_model(_shinobi_model)


func _setup_effect_orb() -> void:
	if effect_orb_mesh == null:
		return
	_orb_stylized_mat = StylizedMaterial.new()
	_orb_stylized_mat.base_color = Color.WHITE
	_orb_stylized_mat.emission_intensity = 2.4
	_orb_stylized_mat.edge_strength = 0.0
	_orb_stylized_mat.rim_strength = 0.0
	_orb_stylized_mat.quantize_shadow_penumbra = false

	_orb_baseline_mat = StandardMaterial3D.new()
	_orb_baseline_mat.albedo_color = Color(0.75, 0.8, 0.88, 1.0)
	_orb_baseline_mat.roughness = 0.4


func _apply_nature_index(index: int) -> void:
	if _natures.is_empty():
		return
	_nature_index = clampi(index, 0, _natures.size() - 1)
	var target: Nature = _natures[_nature_index]
	if nature_renderer != null:
		nature_renderer.apply_nature(target)
	if not _stylized_mode and nature_renderer != null:
		nature_renderer.set_stylized_enabled(false)


func _on_nature_applied(_new_nature: Nature, effect_color: Color) -> void:
	if _orb_stylized_mat != null:
		_orb_stylized_mat.base_color = effect_color
		_orb_stylized_mat.emission_color = effect_color
		_orb_stylized_mat.emission_intensity = 2.4
	if effect_orb_light != null:
		effect_orb_light.light_color = effect_color
		effect_orb_light.light_energy = 1.35 if _stylized_mode else 0.0


func _apply_pipeline_mode(stylized: bool) -> void:
	_stylized_mode = stylized
	if lighting_controller != null and lighting_controller.firefly_field != null:
		lighting_controller.firefly_field.visible = stylized
	if nature_renderer != null:
		nature_renderer.set_stylized_enabled(stylized)
	if effect_orb_mesh != null:
		effect_orb_mesh.material_override = _orb_stylized_mat if stylized else _orb_baseline_mat
	if effect_orb_light != null:
		effect_orb_light.visible = stylized
		effect_orb_light.light_energy = 1.35 if stylized else 0.0

	if _profile_instance != null:
		_profile_instance.edges_enabled = stylized
		_profile_instance.rim_enabled = stylized
		_profile_instance.ao_enabled = stylized
		_profile_instance.contact_shadows_enabled = stylized
		_profile_instance.indirect_light_enabled = stylized

	if stylized:
		if lighting_controller != null:
			lighting_controller.apply_profile()
		if edge_pass != null:
			edge_pass.apply_profile()
	else:
		_apply_before_baseline_lighting()


func _apply_before_baseline_lighting() -> void:
	if lighting_controller == null:
		return
	if lighting_controller.key_light != null:
		lighting_controller.key_light.light_color = Color(1.0, 1.0, 1.0, 1.0)
		lighting_controller.key_light.light_energy = 1.25
	if lighting_controller.world_environment != null and lighting_controller.world_environment.environment != null:
		var env: Environment = lighting_controller.world_environment.environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.45, 0.48, 0.56, 1.0)
		env.ambient_light_energy = 0.4
		env.ssao_enabled = false
		env.sdfgi_enabled = false
	if edge_pass != null:
		edge_pass.apply_profile()


func _apply_resolution(low_res: bool) -> void:
	_use_320 = low_res
	if _profile_instance != null:
		_profile_instance.internal_resolution = Vector2i(320, 180) if low_res else Vector2i(640, 360)
	if camera_controller != null:
		camera_controller.update_camera_transform()


func _update_hud() -> void:
	if hud_label == null:
		return
	var active_name: String = _natures[_nature_index].display_name if _nature_index < _natures.size() else "None"
	var eff_hex: String = nature_renderer.get_effect_color().to_html(false) if nature_renderer != null else "ffffff"
	var res: Vector2i = render_controller.get_internal_resolution() if render_controller != null else Vector2i(640, 360)
	var mode_str: String = "AFTER (Pixel Render Pipeline + Nature Stylized)" if _stylized_mode else "BEFORE (Raw GLB + Flat Neutral Light)"

	hud_label.text = (
		"T-019 Shinobi Mage — %s\n" % mode_str
		+ "Nature: %s | Effect Color: #%s | Camera: 35° Ortho | Internal Res: %dx%d\n" % [
			active_name, eff_hex, res.x, res.y
		]
		+ "[1] Tide  [2] Ember  [3] Spark  [B] Before/After  [R] 320x180 / 640x360  [Space] Turntable"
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

	if nature_renderer == null or render_controller == null:
		push_error("ShinobiRenderTestController: Missing nature_renderer or render_controller.")
		get_tree().quit(1)
		return

	# Verify all 12 material slots exist and are recolored by every Nature.
	var bound_slots: PackedStringArray = nature_renderer.get_bound_slot_names()
	print("ShinobiRenderTestController: Bound slots (%d): %s" % [bound_slots.size(), ", ".join(bound_slots)])
	for n: Nature in _natures:
		var missing: PackedStringArray = PackedStringArray()
		for slot: String in Nature.SLOTS:
			if n.slot_color(slot) == null:
				missing.append(slot)
		print("  Nature %-6s | effect=#%s | missing_slots=%s" % [
			n.display_name, n.effect_color.to_html(false), "none" if missing.is_empty() else ", ".join(missing)
		])

	for low_res: bool in [true, false]:
		_apply_resolution(low_res)
		var res_tag: String = "320x180" if low_res else "640x360"

		# Capture BEFORE (raw GLB, no stylized materials / no EdgePass)
		_apply_nature_index(0)
		_apply_pipeline_mode(false)
		_update_hud()
		await _settle_frames(4)
		render_controller.capture_world_frame().save_png(abs_dir.path_join("%s_before_viewport.png" % res_tag))

		# Capture AFTER for Tide, Ember, Spark swapped at runtime on the SAME model!
		_apply_pipeline_mode(true)
		for i: int in range(_natures.size()):
			_apply_nature_index(i)
			_update_hud()
			await _settle_frames(4)
			var n_id: String = String(_natures[i].id)
			render_controller.capture_world_frame().save_png(abs_dir.path_join("%s_after_%s_viewport.png" % [res_tag, n_id]))
			if i == 0:
				get_tree().root.get_texture().get_image().save_png(
					abs_dir.path_join("%s_after_%s_window.png" % [res_tag, n_id])
				)

	print("ShinobiRenderTestController: Capture complete in ", abs_dir)
	get_tree().quit(0)


func _settle_frames(count: int) -> void:
	for _i: int in range(count):
		await RenderingServer.frame_post_draw
