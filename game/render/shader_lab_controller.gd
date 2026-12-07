class_name ShaderLabController
extends Node3D
## Live hot-reloading 3D pixel-art Shader Lab:
## - Watches .gdshader files on disk (ShaderHotReloader) and updates materials within ~0.2s
## - Live player combat with the two martial styles, and the ANIMATIONS list (AnimationCatalog:
##   base clips plus each style's moves), with slow-mo and scrub
## - Supports Paired (Body Overlay + Attack Slash Arc), Model Overlay (next_pass),
##   Model Surface Replace, and Attack Arc Only modes
## - Auto-generates live uniform sliders & color pickers from the active shader on every reload

enum TargetMode {
	PAIRED_ATTACK = 0,
	MODEL_OVERLAY = 1,
	MODEL_REPLACE = 2,
	ATTACK_ARC_ONLY = 3,
}

enum ModelMode {
	SHINOBI_MAGE = 0,
	GRUNT_DUMMY = 1,
	ARC_ONLY = 2,
	FLUID_COMBAT = 3,
	CHAKRA_JUTSU = 4,
	NINJA_TOOLS = 5,
	## T-107: live combat with the enemy cluster and the arena's CombatHUD, lab panels hidden.
	GAME_VIEW = 6,
	SLIMES = 7,
	## T-126: every nature style in every effect shape, side by side.
	VFX_LIBRARY = 8,
}

var _slime_stage: Node3D
var _slime_previews: Array[SlimeVisual] = []
var _slime_motion: float = 0.8
var _slime_swipe_enabled: bool = false
var _slime_swipe_time: float = 0.0
var _slime_warnings: Array[SlimeSwipeWarning] = []
var _slime_attack: EnemyDef = preload("res://data/enemies/slime/green_enemy.tres")

const COMBAT_HUD_SCENE := preload("res://ui/combat_hud.tscn")
## Left and right panel widths plus margins, so the HUD sits between them when they are shown.
const HUD_LEFT_INSET := 350.0
const HUD_RIGHT_INSET := 392.0

const IMPACT_SHADER := "res://render/impact_burst.gdshader"
const STYLE_PATHS: Array[String] = AnimationCatalog.STYLE_PATHS

const SHINOBI_GLB_PATH := "res://actors/player/model/shinobi_mage.glb"
const TRIPOSG_GLB_PATH := "res://actors/player/model/triposg_trial/ronin_triposg_rigged.glb"
const DEFAULT_BODY_SHADER := "res://render/shaders/lab/attack_chakra_surge.gdshader"
const DEFAULT_ARC_SHADER := "res://render/shaders/lab/attack_ink_stroke.gdshader"
const SAKUGA_MAE_GERI_SHADER := "res://render/shaders/lab/attack_sakuga_mae_geri.gdshader"
const SAKUGA_ROUNDHOUSE_SHADER := "res://render/shaders/lab/attack_sakuga_roundhouse.gdshader"

const NATURE_PATHS: Array[String] = [
	"res://data/natures/fire.tres",
	"res://data/natures/water.tres",
	"res://data/natures/lightning.tres",
	"res://data/natures/stone.tres",
	"res://data/natures/gale.tres",
]

const RESOLUTION_PRESETS: Array[Vector2i] = [
	Vector2i(960, 540),
	Vector2i(640, 360),
	Vector2i(480, 270),
	Vector2i(320, 180),
]

const EXPERIMENT_TOGGLES: Array[Dictionary] = [
	{"prop": "sharp_bilinear_enabled", "label": "Sharp-Bilinear Upscale"},
	{"prop": "supersample_2x_enabled", "label": "2x Supersample Downsample"},
	{"prop": "texel_snapping_enabled", "label": "Texel Grid Light Snapping"},
	{"prop": "hybrid_bloom_enabled", "label": "Hybrid Native-Res Bloom"},
	{"prop": "screentone_enabled", "label": "Manga Screentone (T-112)"},
]

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var lighting_controller: EnvironmentLightingController
@export var edge_pass: EdgePass
@export var nature_renderer: ShinobiNatureRenderer
@export var hot_reloader: ShaderHotReloader
@export var model_turntable: Node3D
@export var camera_rig: Node3D
@export var ui_root: Control

var _profile: VisualStyleProfile
var _natures: Array[Nature] = []
var _nature_index: int = 0
var _res_index: int = 0

var _target_mode: int = TargetMode.PAIRED_ATTACK
var _model_mode: int = ModelMode.SHINOBI_MAGE
var _player_model_index: int = 0
var _player_model_option: OptionButton
var _player_model_bindings: Array[Dictionary] = []
var _triposg_mesh: Mesh
var _active_shader_path: String = DEFAULT_ARC_SHADER
var _shader_files: PackedStringArray = PackedStringArray()

var _combat_preview: ShaderLabCombatPreview
var _style_index: int = 0
var _using_controller: bool = false
var _combat_yaw: float = 0.0
var _style_option: OptionButton
var _move_option: OptionButton
var _live_check: CheckBox
var _mixed_check: CheckBox
## T-110: toggles the taijutsu reach overlay.
var _reach_check: CheckBox
var _combat_status: Label
var _combat_controls: VBoxContainer
var _jutsu_controls: VBoxContainer
## T-107: the arena's real HUD, bound to the lab player (Jutsu and Game View modes).
var _game_hud: CombatHUD
var _words_controls: VBoxContainer
var _live_hint: Label
var _shinobi_instance: Node3D
var _grunt_dummy: Node3D
var _tools_preview: ShaderLabToolsPreview
var _vfx_library: ShaderLabVfxLibrary
var _vfx_controls: VBoxContainer
## T-095: the run's tool on the Ronin (carried / drawn) for the Shinobi Mage model.
var _tool_mount: ToolMount
var _tool_option: OptionButton
var _tool_drawn_check: CheckBox
var _tool_grip_option: OptionButton
var _capture_tool_rig: bool = false
## T-096: --capture-tool-clip=<clip>,<tool>[,<grip>] frame strips of a tool clip.
var _capture_tool_clip: String = ""
var _anim_player: AnimationPlayer
var _preview_voice: CombatVoice
var _slash_arc_pivot: Node3D
var _slash_arc_mesh: MeshInstance3D
var _spin_arc_mesh: MeshInstance3D
var _linear_smear_mesh: MeshInstance3D
var _accent_light: OmniLight3D
var _dust_root: Node3D
var _dust_particles: Array[Dictionary] = []
var _dust_mat: StandardMaterial3D

var _glb_last_mtime: int = 0
var _glb_poll_accum: float = 0.0
var _camera_base_pos: Vector3 = Vector3(0.0, 0.98, 0.0)
var _camera_jolt_enabled: bool = true
var _foot_dust_enabled: bool = true
## Ink strokes are the newest default method. The FX row can toggle their preview.
var _attack_slash_enabled: bool = true
var _prev_attack_progress: float = 0.0

var _body_overlay_mat: ShaderMaterial
var _arc_shader_mat: ShaderMaterial
var _replace_shader_mat: ShaderMaterial
var _saved_surface_mats: Dictionary = {} # instance_id -> Array[Material]

var _current_clip: StringName = &"light_1"
var _is_playing: bool = true
var _playback_speed: float = 0.75
var _attack_progress: float = 0.0
var _auto_spin: bool = false
var _dragging_orbit: bool = false
var _last_drag_x: float = 0.0
var _ui_visible: bool = true
var _reload_flash_timer: float = 0.0
var _last_reload_text: String = "Watching game/render/shaders/lab/*.gdshader"

# UI references
var _left_panel: PanelContainer
var _right_panel: PanelContainer
## T-107: each side panel can fold down to a tab at the window edge.
var _left_collapsed: bool = false
var _right_collapsed: bool = false
var _left_tab: Button
var _right_tab: Button
var _status_banner: PanelContainer
var _status_label: Label
var _status_style: StyleBoxFlat
var _shader_option: OptionButton
var _target_option: OptionButton
var _model_option: OptionButton
var _play_button: Button
var _speed_slider: HSlider
var _speed_value_lbl: Label
var _game_speed: float = 1.0
var _game_speed_slider: HSlider
var _game_speed_value_lbl: Label
var _accel_slider: HSlider
var _accel_value_lbl: Label
var _scrub_slider: HSlider
var _scrub_value_lbl: Label
var _zoom_slider: HSlider
var _zoom_value_lbl: Label
var _spin_check: CheckBox
var _render_preset: OptionButton
var _res_button: Button
var _anim_buttons: Dictionary = {} # StringName -> Button
var _nature_buttons: Array[Button] = []
var _uniforms_vbox: VBoxContainer
var _syncing_scrub: bool = false

var _capture_dir: String = ""
var _capture_started: bool = false
var _capture_fluid: bool = false
var _capture_tools: bool = false
var _capture_vfx: bool = false
var _experiment_checks: Dictionary = {} # prop_name -> CheckBox
## Animation review mode (T-040): scrub, step, onion skins and frame notes.
var _review: ShaderLabReview
var _review_button: Button


func _ready() -> void:
	# The world is rendered in a SubViewport, which must also listen to 3D impacts.
	get_viewport().audio_listener_enable_3d = true
	_parse_cli_args()
	_setup_profile()
	_setup_soft_cel_courtyard()
	_load_natures()
	_setup_materials()
	_spawn_models_and_vfx()
	_setup_slime_preview()
	_setup_hot_reloader()
	_build_lab_ui()
	_setup_review()
	_apply_nature_index(0)
	if camera_rig != null:
		_camera_base_pos = camera_rig.position
	_glb_last_mtime = FileAccess.get_modified_time(ProjectSettings.globalize_path(SHINOBI_GLB_PATH))
	# Launch directly into the Wind Step Light Combo (Mawashi R -> Mawashi L -> 360 Ushiro Mawashi Geri).
	activate_fluid_combat_preset()
	if camera_controller is ThirdPersonCamera:
		(camera_controller as ThirdPersonCamera).orbit_input_enabled = not _ui_visible

	if lighting_controller != null:
		lighting_controller.apply_profile()
	if edge_pass != null:
		edge_pass.apply_profile()

	if not _capture_dir.is_empty():
		call_deferred("_run_capture_sequence")


func _process(delta: float) -> void:
	if _model_mode == ModelMode.SLIMES and _is_playing:
		_update_slime_swipe_preview(delta * _playback_speed)
	if _auto_spin:
		_orbit_preview(delta * 0.55)

	if _reload_flash_timer > 0.0:
		_reload_flash_timer = maxf(0.0, _reload_flash_timer - delta)
		_update_status_banner_style()

	_poll_glb_hot_reload(delta)
	_update_animation_and_attack_progress(delta)
	_update_dust_particles(delta)
	_update_camera_jolt()
	_update_combat_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventJoypadMotion or event is InputEventJoypadButton:
		_using_controller = true
	elif event is InputEventMouseMotion or event is InputEventKey:
		_using_controller = false
	if event is InputEventMouseButton and not _profile.third_person_enabled:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_orbit = mb.pressed and (not _is_live_combat() or mb.alt_pressed)
			_last_drag_x = mb.position.x
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_adjust_zoom(-0.6)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_adjust_zoom(0.6)
	elif event is InputEventMouseMotion and _dragging_orbit and not _profile.third_person_enabled:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var dx: float = mm.position.x - _last_drag_x
		_last_drag_x = mm.position.x
		if model_turntable != null:
			_orbit_preview(dx * 0.01)
	elif event is InputEventKey:
		var ke: InputEventKey = event as InputEventKey
		if not ke.pressed or ke.echo:
			return
		match ke.keycode:
			KEY_SPACE:
				if not _is_live_combat():
					_toggle_play_pause()
			KEY_P:
				_toggle_play_pause()
			KEY_TAB:
				_apply_nature_index((_nature_index + 1) % maxi(1, _natures.size()))
			KEY_Q:
				if model_turntable != null and not _is_live_combat():
					_orbit_preview(-0.35)
			KEY_E:
				if model_turntable != null and not _is_live_combat():
					_orbit_preview(0.35)
			KEY_R:
				if hot_reloader != null:
					hot_reloader.force_reload_all()
			KEY_G:
				reload_animations_from_glb()
			KEY_F2:
				set_review_active(_review == null or not _review.active)
			KEY_F1:
				_cycle_resolution()
			KEY_F8:
				set_player_model(1 - _player_model_index)
			KEY_H:
				set_ui_visible(not _ui_visible)
	elif event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		# Back / View shows or hides the lab panels, so a controller can leave Game View.
		if jb.pressed and jb.button_index == JOY_BUTTON_BACK:
			set_ui_visible(not _ui_visible)


## Shows or hides the lab panels (H, or Back on a controller). The game HUD moves into the space.
func set_ui_visible(value: bool) -> void:
	_ui_visible = value
	if camera_controller is ThirdPersonCamera:
		(camera_controller as ThirdPersonCamera).orbit_input_enabled = not value
	_refresh_panels()


## T-107: folds one side panel down to a small tab at the window edge, or opens it again.
func set_panel_collapsed(left: bool, collapsed: bool) -> void:
	if left:
		_left_collapsed = collapsed
	else:
		_right_collapsed = collapsed
	_refresh_panels()


func _is_left_panel_open() -> bool:
	return _ui_visible and not _left_collapsed


func _is_right_panel_open() -> bool:
	return _ui_visible and not _right_collapsed and (_review == null or not _review.active)


## Applies H / Back (all panels), each panel's collapse state and review mode in one place.
func _refresh_panels() -> void:
	if _left_panel != null:
		_left_panel.visible = _is_left_panel_open()
	if _right_panel != null:
		_right_panel.visible = _is_right_panel_open()
	if _left_tab != null:
		_left_tab.visible = _ui_visible and _left_collapsed
	if _right_tab != null:
		_right_tab.visible = _ui_visible and _right_collapsed and (_review == null or not _review.active)
	if _status_banner != null:
		_status_banner.visible = _ui_visible
	_update_game_hud_layout()


## The collapse button in a panel's title row, and the edge tab that brings the panel back.
func _make_panel_header(parent: VBoxContainer, title: String, left: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var lbl: Label = _make_section_title(title)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var collapse := _make_button("◀" if left else "▶", Color(0.12, 0.16, 0.26, 0.95))
	collapse.name = "CollapseButton"
	collapse.size_flags_horizontal = Control.SIZE_SHRINK_END
	collapse.custom_minimum_size = Vector2(30.0, 0.0)
	collapse.tooltip_text = "Collapse this panel"
	collapse.pressed.connect(func() -> void: set_panel_collapsed(left, true))
	if left:
		row.add_child(lbl)
		row.add_child(collapse)
	else:
		row.add_child(collapse)
		row.add_child(lbl)

	var tab := _make_button(("▶  " + title) if left else (title + "  ◀"), Color(0.05, 0.07, 0.12, 0.92))
	tab.name = "LeftPanelTab" if left else "RightPanelTab"
	tab.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tab.tooltip_text = "Open this panel"
	tab.visible = false
	tab.set_anchors_preset(Control.PRESET_TOP_LEFT if left else Control.PRESET_TOP_RIGHT)
	tab.grow_horizontal = Control.GROW_DIRECTION_END if left else Control.GROW_DIRECTION_BEGIN
	tab.offset_left = 16.0 if left else -16.0
	tab.offset_right = 16.0 if left else -16.0
	tab.offset_top = 16.0
	tab.pressed.connect(func() -> void: set_panel_collapsed(left, false))
	ui_root.add_child(tab)
	if left:
		_left_tab = tab
	else:
		_right_tab = tab


func set_target_mode(mode: int) -> void:
	_target_mode = clampi(mode, TargetMode.PAIRED_ATTACK, TargetMode.ATTACK_ARC_ONLY)
	if _target_option != null and _target_option.selected != _target_mode:
		_target_option.select(_target_mode)
	_apply_target_mode()
	_rebuild_uniform_inspector()


func _is_combat_mode() -> bool:
	return _model_mode in [ModelMode.FLUID_COMBAT, ModelMode.CHAKRA_JUTSU, ModelMode.GAME_VIEW]


func set_model_mode(mode: int) -> void:
	var was_game_view: bool = _model_mode == ModelMode.GAME_VIEW
	_model_mode = clampi(mode, ModelMode.SHINOBI_MAGE, ModelMode.VFX_LIBRARY)
	if camera_controller is ThirdPersonCamera:
		(camera_controller as ThirdPersonCamera).follow_target = _slime_stage if _model_mode == ModelMode.SLIMES else (_combat_preview.player if _is_combat_mode() else _shinobi_instance)
	if _slime_stage != null:
		_slime_stage.visible = _model_mode == ModelMode.SLIMES
	if _dust_root != null:
		_dust_root.visible = _model_mode != ModelMode.SLIMES
	var combat: bool = _is_combat_mode()
	var game_view: bool = _model_mode == ModelMode.GAME_VIEW
	# Jutsu mode and Game View both fight the 3-enemy cluster and show the game HUD.
	var jutsu_mode: bool = _model_mode == ModelMode.CHAKRA_JUTSU or game_view
	if _review != null and _review.active and _model_mode != ModelMode.SHINOBI_MAGE:
		set_review_active(false)
	if camera_controller is ShaderLabCamera:
		(camera_controller as ShaderLabCamera).preview_yaw = _combat_yaw if combat else 0.0
	if _model_option != null and _model_option.selected != _model_mode:
		_model_option.select(_model_mode)
	if _shinobi_instance != null:
		_shinobi_instance.visible = (_model_mode == ModelMode.SHINOBI_MAGE)
	if _grunt_dummy != null:
		_grunt_dummy.visible = (_model_mode == ModelMode.GRUNT_DUMMY)
	var tools_mode: bool = (_model_mode == ModelMode.NINJA_TOOLS)
	var vfx_mode: bool = (_model_mode == ModelMode.VFX_LIBRARY)
	if model_turntable != null:
		model_turntable.visible = not tools_mode and not vfx_mode
	if _tools_preview != null:
		_tools_preview.visible = tools_mode
	if _vfx_library != null:
		_vfx_library.visible = vfx_mode
	if _vfx_controls != null:
		(_vfx_controls.get_parent() as Control).visible = vfx_mode
	if _combat_preview != null:
		_combat_preview.set_chakra_showcase_mode(jutsu_mode)
		_combat_preview.set_enabled(combat)
		if jutsu_mode:
			_combat_preview.set_live_controls(true)
			_combat_preview.reset()
	if _combat_controls != null:
		_combat_controls.visible = combat
	if _jutsu_controls != null:
		_jutsu_controls.visible = jutsu_mode
	if _words_controls != null:
		(_words_controls.get_parent() as Control).visible = combat
	if _game_hud != null:
		_game_hud.visible = jutsu_mode
	if game_view:
		set_ui_visible(false)
	elif was_game_view:
		set_ui_visible(true)
	else:
		_update_game_hud_layout()
	if _anim_player != null:
		_anim_player.speed_scale = 0.0 if combat else _playback_speed
	if _speed_slider != null:
		_speed_slider.max_value = 1.0 if combat else 1.5
		_playback_speed = minf(_playback_speed, _speed_slider.max_value)
	_apply_target_mode()


## T-116: swap geometry on the existing rig, keeping live clips, cloth and tool bindings.
## 0 = current Ronin; 1 = TripoSG trial. Applies to model review and the combat player.
func set_player_model(index: int) -> bool:
	if index < 0 or index > 1:
		return false
	if index == _player_model_index:
		return true
	if _player_model_bindings.is_empty() and not _prepare_player_model_bindings():
		if _player_model_option != null:
			_player_model_option.select(_player_model_index)
		return false
	for binding: Dictionary in _player_model_bindings:
		var model: Node3D = binding["root"] as Node3D
		var instance: MeshInstance3D = binding["instance"] as MeshInstance3D
		var renderer: ShinobiNatureRenderer = binding["renderer"] as ShinobiNatureRenderer
		var appearance: Nature = renderer.nature
		_restore_model_materials(model)
		renderer.bind_model(null)
		for surface: int in instance.get_surface_override_material_count():
			instance.set_surface_override_material(surface, null)
		instance.material_override = null
		instance.mesh = _triposg_mesh if index == 1 else binding["original_mesh"] as Mesh
		instance.skin = binding["triposg_skin"] as Skin if index == 1 else binding["original_skin"] as Skin
		renderer.bind_model(model)
		if appearance != null:
			renderer.apply_nature(appearance)
		_cache_original_model_materials(model, false)
	_player_model_index = index
	if _player_model_option != null:
		_player_model_option.select(index)
	if _review != null:
		_review._model_scene = load(TRIPOSG_GLB_PATH if index == 1 else SHINOBI_GLB_PATH) as PackedScene
		if not _review._ghosts.is_empty():
			_review._build_ghosts()
			if _review.active:
				_review.apply_pose()
			else:
				_review._set_ghosts_visible(false)
	_apply_target_mode()
	return true


func get_player_model() -> int:
	return _player_model_index


func _prepare_player_model_bindings() -> bool:
	var packed: PackedScene = load(TRIPOSG_GLB_PATH) as PackedScene
	if packed == null:
		push_error("Shader Lab: TripoSG model is unavailable")
		return false
	var candidate: Node3D = packed.instantiate() as Node3D
	var candidate_mesh: MeshInstance3D = _player_model_mesh(candidate)
	var candidate_skeleton: Skeleton3D = _player_model_skeleton(candidate)
	if candidate_mesh == null or candidate_skeleton == null:
		candidate.free()
		return false
	var bindings: Array[Dictionary] = []
	for model: Node3D in [_shinobi_instance, _combat_preview.player.shinobi_model]:
		var instance: MeshInstance3D = _player_model_mesh(model)
		var skeleton: Skeleton3D = _player_model_skeleton(model)
		if instance == null or skeleton == null:
			candidate.free()
			return false
		var skin: Skin = candidate_mesh.skin.duplicate() as Skin
		for bind: int in skin.get_bind_count():
			var bone_name: StringName = skin.get_bind_name(bind)
			if bone_name.is_empty():
				bone_name = candidate_skeleton.get_bone_name(skin.get_bind_bone(bind))
			var target: int = skeleton.find_bone(bone_name)
			var source: int = candidate_skeleton.find_bone(bone_name)
			if target < 0 or source < 0 or not skeleton.get_bone_rest(target).is_equal_approx(candidate_skeleton.get_bone_rest(source)):
				push_error("Shader Lab: incompatible TripoSG bone %s" % bone_name)
				candidate.free()
				return false
			skin.set_bind_bone(bind, target)
			skin.set_bind_name(bind, bone_name)
		var renderer: ShinobiNatureRenderer = nature_renderer if model == _shinobi_instance else _combat_preview.player.nature_renderer
		bindings.append({"root": model, "instance": instance, "renderer": renderer,
			"original_mesh": instance.mesh, "original_skin": instance.skin, "triposg_skin": skin})
	_triposg_mesh = candidate_mesh.mesh
	_player_model_bindings = bindings
	candidate.free()
	return true


func _player_model_mesh(node: Node) -> MeshInstance3D:
	if node is MeshInstance3D and (node as MeshInstance3D).skin != null:
		return node as MeshInstance3D
	for child: Node in node.get_children():
		var found: MeshInstance3D = _player_model_mesh(child)
		if found != null:
			return found
	return null


func _player_model_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child: Node in node.get_children():
		var found: Skeleton3D = _player_model_skeleton(child)
		if found != null:
			return found
	return null


func select_shader_path(res_path: String) -> void:
	if res_path.is_empty():
		return
	_active_shader_path = res_path
	_apply_target_mode()
	_rebuild_uniform_inspector()
	if _shader_option != null:
		for i: int in range(_shader_files.size()):
			if _shader_files[i] == res_path:
				_shader_option.select(i)
				break


## Play one clip on the model (leaves live combat). It loops until another clip is chosen.
func play_animation_clip(clip: StringName) -> void:
	if _is_combat_mode():
		set_model_mode(ModelMode.SHINOBI_MAGE)
	_play_clip(clip, true)


func get_inspected_material() -> ShaderMaterial:
	match _target_mode:
		TargetMode.PAIRED_ATTACK:
			return _body_overlay_mat if _active_shader_path == DEFAULT_BODY_SHADER else _arc_shader_mat
		TargetMode.MODEL_OVERLAY:
			return _body_overlay_mat
		TargetMode.MODEL_REPLACE:
			return _replace_shader_mat
		TargetMode.ATTACK_ARC_ONLY:
			return _arc_shader_mat
	return _arc_shader_mat


func _setup_profile() -> void:
	var base: VisualStyleProfile = render_controller.style_profile if render_controller != null else null
	_profile = base.duplicate() as VisualStyleProfile if base != null else VisualStyleProfile.new()
	_profile.internal_resolution = RESOLUTION_PRESETS[0]
	_profile.camera_pitch_degrees = 35.0
	_profile.ortho_size = 11.0
	_profile.volumetric_fog_enabled = false
	_profile.fog_enabled = false
	_profile.bloom_enabled = true


	if render_controller != null:
		render_controller.style_profile = _profile
	if camera_controller != null:
		camera_controller.style_profile = _profile
	if lighting_controller != null:
		lighting_controller.style_profile = _profile
	if edge_pass != null:
		edge_pass.style_profile = _profile
	if nature_renderer != null:
		nature_renderer.style_profile = _profile


func _load_natures() -> void:
	_natures.clear()
	for path: String in NATURE_PATHS:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Nature:
				_natures.append(res as Nature)


func _setup_materials() -> void:
	_body_overlay_mat = ShaderMaterial.new()
	_body_overlay_mat.render_priority = 12
	_arc_shader_mat = ShaderMaterial.new()
	_arc_shader_mat.render_priority = 16
	_replace_shader_mat = ShaderMaterial.new()
	_replace_shader_mat.render_priority = 0


func _spawn_models_and_vfx() -> void:
	if model_turntable == null:
		model_turntable = Node3D.new()
		model_turntable.name = "ModelTurntable"
		add_child(model_turntable)

	# 1. Rigged Shinobi Mage (all 15 T-018 animations).
	if ResourceLoader.exists(SHINOBI_GLB_PATH):
		var packed: PackedScene = load(SHINOBI_GLB_PATH) as PackedScene
		if packed != null:
			_shinobi_instance = packed.instantiate() as Node3D
			_shinobi_instance.name = "ShinobiMage"
			model_turntable.add_child(_shinobi_instance)
			_anim_player = _find_animation_player(_shinobi_instance)
			if nature_renderer != null:
				nature_renderer.bind_model(_shinobi_instance)
			_tool_mount = ToolMount.new()
			_tool_mount.name = "ToolMount"
			_tool_mount.style_profile = _profile
			add_child(_tool_mount)
			_tool_mount.bind_model(_shinobi_instance)

	# 2. Grunt Dummy model (for previewing enemy/hit/status shaders).
	_grunt_dummy = _build_grunt_dummy()
	_grunt_dummy.visible = false
	model_turntable.add_child(_grunt_dummy)

	# 2b. Ninja tool models and the wire demo (T-094). Not on the turntable: it spins on its own.
	_tools_preview = ShaderLabToolsPreview.new()
	_tools_preview.name = "NinjaToolsPreview"
	_tools_preview.visible = false
	add_child(_tools_preview)
	_tools_preview.setup(_profile)

	# 3. Sweeping 3D Crescent Attack Slash Arc attached to the turntable.
	_slash_arc_pivot = Node3D.new()
	_slash_arc_pivot.name = "SlashArcPivot"
	_slash_arc_pivot.position = Vector3(0.0, 0.98, 0.0)
	model_turntable.add_child(_slash_arc_pivot)

	_slash_arc_mesh = MeshInstance3D.new()
	_slash_arc_mesh.name = "SlashArcMesh"
	_slash_arc_mesh.mesh = _build_crescent_arc_mesh(0.56, 1.85, 225.0, 40)
	_slash_arc_mesh.material_override = _arc_shader_mat
	_slash_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slash_arc_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_slash_arc_pivot.add_child(_slash_arc_mesh)

	# 3a2. Wide 315-degree reverse circular smear ring for 360 Ushiro Mawashi Geri (light_3).
	_spin_arc_mesh = MeshInstance3D.new()
	_spin_arc_mesh.name = "SpinArcMesh"
	_spin_arc_mesh.mesh = _build_crescent_arc_mesh(0.52, 1.98, 315.0, 56)
	_spin_arc_mesh.material_override = _arc_shader_mat
	_spin_arc_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_spin_arc_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_spin_arc_mesh.visible = false
	_slash_arc_pivot.add_child(_spin_arc_mesh)

	# 3b. Linear Sakuga Thrust Smear & Speed-Lines Mesh (crossed tapered planes along +Z kick vector).
	_linear_smear_mesh = MeshInstance3D.new()
	_linear_smear_mesh.name = "LinearSmearMesh"
	_linear_smear_mesh.mesh = _build_linear_thrust_smear_mesh(0.18, 2.05, 0.34, 0.92)
	_linear_smear_mesh.material_override = _arc_shader_mat
	_linear_smear_mesh.position = Vector3(0.14, 0.94, 0.05)
	_linear_smear_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_linear_smear_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_linear_smear_mesh.visible = false
	model_turntable.add_child(_linear_smear_mesh)

	# 3c. Grounded Foot-Dust Container (restrained physical dust puffs on launch & plant).
	_dust_root = Node3D.new()
	_dust_root.name = "FootDustRoot"
	model_turntable.add_child(_dust_root)
	_dust_mat = StandardMaterial3D.new()
	_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_dust_mat.albedo_color = preload("res://render/default_combat_feedback_profile.tres").vfx_paper_color.darkened(0.12)
	_dust_mat.albedo_color.a = 0.72

	# 4. Nature-tinted accent light near the model so wet floor SSR & rim catch attack glow.
	_accent_light = OmniLight3D.new()
	_accent_light.name = "AttackAccentLight"
	_accent_light.position = Vector3(0.0, 1.25, 0.95)
	_accent_light.light_energy = 1.65
	_accent_light.omni_range = 6.5
	_accent_light.omni_attenuation = 1.4
	_accent_light.shadow_enabled = false
	model_turntable.add_child(_accent_light)

	_combat_preview = ShaderLabCombatPreview.new()
	_combat_preview.name = "FluidCombatPreview"
	add_child(_combat_preview)
	_combat_preview.player.apply_style_profile(_profile)
	_combat_preview.contact.connect(_on_combat_contact)
	_combat_preview.move_changed.connect(_on_combat_move)
	_preview_voice = CombatVoice.new()
	_preview_voice.feedback = _combat_preview.player.feedback_profile
	# T-126: nature styles in every effect shape. Shares the player's feedback profile, so the
	# ink brushwork controls apply to it too.
	_vfx_library = ShaderLabVfxLibrary.new()
	_vfx_library.name = "VfxLibrary"
	_vfx_library.visible = false
	add_child(_vfx_library)
	_vfx_library.setup(_combat_preview.player.feedback_profile)
	_shinobi_instance.add_child(_preview_voice)
	_cache_original_model_materials(_shinobi_instance)
	_cache_original_model_materials(_grunt_dummy)
	_cache_original_model_materials(_combat_preview.player.shinobi_model, false)


func _build_grunt_dummy() -> Node3D:
	var root := Node3D.new()
	root.name = "GruntDummy"

	var body_mat := StylizedMaterial.new()
	body_mat.base_color = Color(0.46, 0.50, 0.36, 1.0)
	body_mat.rim_strength = 0.18
	body_mat.apply_profile(_profile)

	var body := MeshInstance3D.new()
	body.name = "Body"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.28
	cyl.bottom_radius = 0.44
	cyl.height = 1.25
	cyl.radial_segments = 16
	body.mesh = cyl
	body.material_override = body_mat
	body.position = Vector3(0.0, 0.625, 0.0)
	root.add_child(body)

	var head := MeshInstance3D.new()
	head.name = "Head"
	var sph := SphereMesh.new()
	sph.radius = 0.28
	sph.height = 0.56
	head.mesh = sph
	head.material_override = body_mat.duplicate() as StylizedMaterial
	head.position = Vector3(0.0, 1.46, 0.0)
	root.add_child(head)
	return root


func _build_crescent_arc_mesh(inner_r: float, outer_r: float, sweep_deg: float, segments: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half_rad: float = deg_to_rad(sweep_deg * 0.5)
	for i: int in range(segments):
		var t0: float = float(i) / float(segments)
		var t1: float = float(i + 1) / float(segments)
		var a0: float = lerpf(-half_rad, half_rad, t0)
		var a1: float = lerpf(-half_rad, half_rad, t1)

		var in0 := Vector3(sin(a0) * inner_r, 0.0, cos(a0) * inner_r)
		var out0 := Vector3(sin(a0) * outer_r, 0.0, cos(a0) * outer_r)
		var in1 := Vector3(sin(a1) * inner_r, 0.0, cos(a1) * inner_r)
		var out1 := Vector3(sin(a1) * outer_r, 0.0, cos(a1) * outer_r)

		# Triangle 1
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(t0, 0.0))
		st.add_vertex(in0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(t0, 1.0))
		st.add_vertex(out0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(t1, 1.0))
		st.add_vertex(out1)

		# Triangle 2
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(t0, 0.0))
		st.add_vertex(in0)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(t1, 1.0))
		st.add_vertex(out1)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(t1, 0.0))
		st.add_vertex(in1)
	return st.commit()


func _build_linear_thrust_smear_mesh(z_start: float, z_end: float, half_w_start: float, half_w_end: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments: int = 12
	# Build two crossed planes (horizontal + vertical) so the linear smear reads crisply from 3/4 side & ortho views.
	for plane_idx: int in range(2):
		for i: int in range(segments):
			var t0: float = float(i) / float(segments)
			var t1: float = float(i + 1) / float(segments)
			var z0: float = lerpf(z_start, z_end, t0)
			var z1: float = lerpf(z_start, z_end, t1)
			var w0: float = lerpf(half_w_start, half_w_end, t0)
			var w1: float = lerpf(half_w_start, half_w_end, t1)
			var a0: Vector3
			var b0: Vector3
			var a1: Vector3
			var b1: Vector3
			var nrm: Vector3
			if plane_idx == 0:
				a0 = Vector3(-w0, 0.0, z0)
				b0 = Vector3(w0, 0.0, z0)
				a1 = Vector3(-w1, 0.0, z1)
				b1 = Vector3(w1, 0.0, z1)
				nrm = Vector3.UP
			else:
				a0 = Vector3(0.0, -w0 * 0.72, z0)
				b0 = Vector3(0.0, w0 * 0.72, z0)
				a1 = Vector3(0.0, -w1 * 0.72, z1)
				b1 = Vector3(0.0, w1 * 0.72, z1)
				nrm = Vector3.RIGHT

			st.set_normal(nrm)
			st.set_uv(Vector2(t0, 0.0))
			st.add_vertex(a0)
			st.set_normal(nrm)
			st.set_uv(Vector2(t0, 1.0))
			st.add_vertex(b0)
			st.set_normal(nrm)
			st.set_uv(Vector2(t1, 1.0))
			st.add_vertex(b1)

			st.set_normal(nrm)
			st.set_uv(Vector2(t0, 0.0))
			st.add_vertex(a0)
			st.set_normal(nrm)
			st.set_uv(Vector2(t1, 1.0))
			st.add_vertex(b1)
			st.set_normal(nrm)
			st.set_uv(Vector2(t1, 0.0))
			st.add_vertex(a1)
	return st.commit()


## Set-up for the --capture-dir kick stills (model view, three-quarter angle, roundhouse shader).
func _prepare_kick_capture() -> void:
	set_model_mode(ModelMode.SHINOBI_MAGE)
	_model_mode = ModelMode.SHINOBI_MAGE
	if _model_option != null:
		_model_option.select(_model_mode)
	if _shinobi_instance != null:
		_shinobi_instance.visible = true
	if _grunt_dummy != null:
		_grunt_dummy.visible = false
	# Three-quarter front-side view that clearly captures both Mawashi Geri arcs and the 360 spin.
	if model_turntable != null:
		model_turntable.rotation.y = deg_to_rad(-34.0)
	_playback_speed = 0.85
	if _speed_slider != null:
		_speed_slider.set_value_no_signal(_playback_speed)
	if _speed_value_lbl != null:
		_speed_value_lbl.text = "%.2fx" % _playback_speed
	_target_mode = TargetMode.ATTACK_ARC_ONLY
	if _target_option != null:
		_target_option.select(_target_mode)
	if FileAccess.file_exists(ProjectSettings.globalize_path(SAKUGA_ROUNDHOUSE_SHADER)):
		_active_shader_path = SAKUGA_ROUNDHOUSE_SHADER
	_apply_target_mode()
	_populate_shader_dropdown()
	_rebuild_uniform_inspector()


## Clean model stage for offline capture scripts (`art/characters/*/capture_*.gd`): the Shinobi
## alone, with no body overlay, slash meshes or turntable spin. The lab stops driving the
## AnimationPlayer, so the caller can play and seek clips itself. Returns the model.
func prepare_model_capture() -> Node3D:
	set_model_mode(ModelMode.SHINOBI_MAGE)
	set_target_mode(TargetMode.ATTACK_ARC_ONLY)
	for mesh: MeshInstance3D in [_slash_arc_mesh, _spin_arc_mesh, _linear_smear_mesh]:
		if mesh != null:
			mesh.visible = false
	_auto_spin = false
	if model_turntable != null:
		model_turntable.rotation = Vector3.ZERO
	set_process(false)
	set_physics_process(false)
	return _shinobi_instance


func reload_animations_from_glb() -> bool:
	var abs_glb: String = ProjectSettings.globalize_path(SHINOBI_GLB_PATH)
	if not FileAccess.file_exists(abs_glb) or _anim_player == null:
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err: int = doc.append_from_file(abs_glb, state)
	if err != OK:
		return false
	var temp_root: Node = doc.generate_scene(state)
	if temp_root == null:
		return false
	var temp_ap: AnimationPlayer = _find_animation_player(temp_root)
	var updated_count: int = 0
	if temp_ap != null:
		var libraries: Array[AnimationLibrary] = []
		var players: Array[AnimationPlayer] = [_anim_player, _combat_preview.player.animator._anim_player, _combat_preview.target._animator._anim_player]
		for animation_player: AnimationPlayer in players:
			var library: AnimationLibrary = animation_player.get_animation_library("")
			if library == null:
				library = AnimationLibrary.new()
				animation_player.add_animation_library("", library)
			if not libraries.has(library):
				libraries.append(library)
		for raw_name: StringName in temp_ap.get_animation_list():
			var clip_anim: Animation = temp_ap.get_animation(raw_name)
			if clip_anim == null:
				continue
			var clean_name: String = String(raw_name)
			var should_loop: bool = clean_name.ends_with("-loop")
			if should_loop:
				clean_name = clean_name.trim_suffix("-loop")
			var dup: Animation = clip_anim.duplicate(true) as Animation
			dup.loop_mode = Animation.LOOP_LINEAR if should_loop else Animation.LOOP_NONE
			var key := StringName(clean_name)
			for library: AnimationLibrary in libraries:
				if library.has_animation(key):
					library.remove_animation(key)
				library.add_animation(key, dup)
			updated_count += 1
	temp_root.free()
	if updated_count > 0:
		_glb_last_mtime = FileAccess.get_modified_time(abs_glb)
		var td: Dictionary = Time.get_time_dict_from_system()
		var ts: String = "%02d:%02d:%02d" % [int(td["hour"]), int(td["minute"]), int(td["second"])]
		_last_reload_text = "RELOADED %d GLB ANIMS at %s" % [updated_count, ts]
		_reload_flash_timer = 1.8
		_update_status_banner_style()
		if _is_combat_mode():
			_combat_preview.resample_current()
		else:
			_play_clip(_current_clip, true)
		return true
	return false


func _poll_glb_hot_reload(delta: float) -> void:
	_glb_poll_accum += delta
	if _glb_poll_accum < 0.5:
		return
	_glb_poll_accum = 0.0
	var abs_glb: String = ProjectSettings.globalize_path(SHINOBI_GLB_PATH)
	if not FileAccess.file_exists(abs_glb):
		return
	var mtime: int = FileAccess.get_modified_time(abs_glb)
	if _glb_last_mtime != 0 and mtime != _glb_last_mtime:
		reload_animations_from_glb()
	_glb_last_mtime = mtime


func _spawn_foot_dust_burst(origin: Vector3, count: int, speed_scale: float) -> void:
	if not _foot_dust_enabled or _dust_root == null:
		return
	for i: int in range(count):
		var angle: float = (float(i) / float(maxi(1, count))) * TAU + _attack_progress * 3.0
		var puff := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.065 + (i % 3) * 0.018
		sph.height = sph.radius * 1.6
		sph.radial_segments = 6
		sph.rings = 3
		puff.mesh = sph
		var mat: StandardMaterial3D = _dust_mat.duplicate() as StandardMaterial3D
		puff.material_override = mat
		puff.position = origin + Vector3(cos(angle) * 0.08, 0.05, sin(angle) * 0.08)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_dust_root.add_child(puff)
		var vel := Vector3(cos(angle) * 0.85, 0.55 + (i % 2) * 0.25, sin(angle) * 0.85 - 0.35) * speed_scale
		_dust_particles.append({
			"node": puff,
			"mat": mat,
			"vel": vel,
			"age": 0.0,
			"life": 0.42 + (i % 3) * 0.08,
		})


func _update_dust_particles(delta: float) -> void:
	var keep: Array[Dictionary] = []
	for p: Dictionary in _dust_particles:
		var node: MeshInstance3D = p["node"] as MeshInstance3D
		var mat: StandardMaterial3D = p["mat"] as StandardMaterial3D
		var age: float = float(p["age"]) + delta
		var life: float = float(p["life"])
		if node == null or age >= life:
			if node != null:
				node.queue_free()
			continue
		var vel: Vector3 = p["vel"] as Vector3
		vel.y = maxf(-0.35, vel.y - delta * 1.45)
		vel.x *= maxf(0.0, 1.0 - delta * 2.8)
		vel.z *= maxf(0.0, 1.0 - delta * 2.8)
		node.position += vel * delta
		node.position.y = maxf(0.03, node.position.y)
		var t: float = age / life
		var s: float = 0.85 + t * 0.95
		node.scale = Vector3(s, s * 0.72, s)
		if mat != null:
			mat.albedo_color.a = (1.0 - t) * 0.68
		p["vel"] = vel
		p["age"] = age
		keep.append(p)
	_dust_particles = keep


func _spawn_circular_dust_ring(radius: float, count: int, speed_scale: float) -> void:
	if not _foot_dust_enabled or _dust_root == null:
		return
	# Restrained, organic swirling dust wisps (irregular angles & radii — never a uniform geometric ring).
	var wisp_count: int = mini(count, 5)
	for i: int in range(wisp_count):
		var jitter: float = sin(float(i) * 4.7 + _attack_progress * 11.0) * 0.45
		var angle: float = (float(i) / float(maxi(1, wisp_count))) * TAU + jitter
		var r_var: float = radius * (0.35 + 0.30 * abs(cos(float(i) * 2.3)))
		var puff := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.045 + (i % 3) * 0.015
		sph.height = sph.radius * 1.15
		sph.radial_segments = 6
		sph.rings = 3
		puff.mesh = sph
		var mat: StandardMaterial3D = _dust_mat.duplicate() as StandardMaterial3D
		mat.albedo_color.a = 0.42
		puff.material_override = mat
		puff.position = Vector3(cos(angle) * r_var, 0.03, sin(angle) * r_var)
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		_dust_root.add_child(puff)
		var tangent := Vector3(-sin(angle), 0.25, cos(angle)) * 0.85
		var radial := Vector3(cos(angle), 0.0, sin(angle)) * 0.45
		_dust_particles.append({
			"node": puff,
			"mat": mat,
			"vel": (tangent + radial) * speed_scale,
			"age": 0.0,
			"life": 0.36 + (i % 3) * 0.07,
		})


func _update_camera_jolt() -> void:
	if _is_combat_mode() and _combat_preview != null:
		if camera_rig != null:
			camera_rig.global_position = _combat_preview.player.global_position + Vector3.UP * 0.98
		return
	if camera_rig == null:
		return
	var jolt_clip: bool = (
		_current_clip == &"charged_heavy"
		or _current_clip == &"light_1"
		or _current_clip == &"light_2"
		or _current_clip == &"light_3"
	)
	if not _camera_jolt_enabled or not jolt_clip:
		camera_rig.position = _camera_base_pos
		return
	var start_t: float = 0.47 if _current_clip != &"light_3" else 0.49
	var end_t: float = start_t + 0.12
	if _attack_progress >= start_t and _attack_progress <= end_t:
		var u: float = (_attack_progress - start_t) / 0.12
		var decay: float = pow(1.0 - u, 1.8)
		var jolt_dir: Vector3 = Vector3(0.0, 0.0, 1.0)
		if model_turntable != null:
			jolt_dir = (model_turntable.global_basis * Vector3(0.0, 0.0, 1.0)).normalized()
		var amp: float = 0.105 if _current_clip == &"light_3" else 0.08
		var wave: float = sin(u * PI * 3.0)
		camera_rig.position = _camera_base_pos + jolt_dir * (amp * decay) + Vector3(0.0, 0.028 * wave * decay, 0.0)
	else:
		camera_rig.position = _camera_base_pos


func _setup_hot_reloader() -> void:
	if hot_reloader == null:
		hot_reloader = ShaderHotReloader.new()
		hot_reloader.name = "ShaderHotReloader"
		add_child(hot_reloader)
	if not hot_reloader.shader_reloaded.is_connected(_on_shader_reloaded):
		hot_reloader.shader_reloaded.connect(_on_shader_reloaded)
	if not hot_reloader.shader_reload_failed.is_connected(_on_shader_reload_failed):
		hot_reloader.shader_reload_failed.connect(_on_shader_reload_failed)
	if not hot_reloader.lab_files_changed.is_connected(_on_lab_files_changed):
		hot_reloader.lab_files_changed.connect(_on_lab_files_changed)

	_shader_files = hot_reloader.discover_lab_shaders()
	_shader_files.append(IMPACT_SHADER)
	for p: String in _shader_files:
		hot_reloader.watch_shader(p)
	if not _shader_files.is_empty() and not _shader_files.has(_active_shader_path):
		_active_shader_path = _shader_files[0]


func _apply_target_mode() -> void:
	if _model_mode == ModelMode.SLIMES:
		for mesh: MeshInstance3D in [_slash_arc_mesh, _spin_arc_mesh, _linear_smear_mesh]:
			if mesh != null:
				mesh.hide()
		return
	if hot_reloader == null:
		return
	hot_reloader.unbind_material(_body_overlay_mat)
	hot_reloader.unbind_material(_arc_shader_mat)
	hot_reloader.unbind_material(_replace_shader_mat)

	var active_model: Node3D = _shinobi_instance if _model_mode == ModelMode.SHINOBI_MAGE else _grunt_dummy
	if _is_combat_mode():
		active_model = _combat_preview.player.shinobi_model
		_restore_model_materials(active_model)
	_restore_model_materials(_shinobi_instance)
	_restore_model_materials(_grunt_dummy)

	var use_linear_smear: bool = (_active_shader_path == SAKUGA_MAE_GERI_SHADER)
	var use_spin_ring: bool = (not use_linear_smear and _current_clip == &"light_3")
	match _target_mode:
		TargetMode.PAIRED_ATTACK:
			var body_path: String = DEFAULT_BODY_SHADER if FileAccess.file_exists(ProjectSettings.globalize_path(DEFAULT_BODY_SHADER)) else _active_shader_path
			var arc_path: String = DEFAULT_ARC_SHADER if FileAccess.file_exists(ProjectSettings.globalize_path(DEFAULT_ARC_SHADER)) else _active_shader_path
			hot_reloader.bind_material(body_path, _body_overlay_mat)
			hot_reloader.bind_material(arc_path, _arc_shader_mat)
			if _model_mode != ModelMode.ARC_ONLY:
				_set_model_next_pass(active_model, _body_overlay_mat, not _is_combat_mode())
			if _slash_arc_mesh != null:
				_slash_arc_mesh.visible = (not use_linear_smear and not use_spin_ring)
				_slash_arc_mesh.material_override = _arc_shader_mat
			if _spin_arc_mesh != null:
				_spin_arc_mesh.visible = use_spin_ring
				_spin_arc_mesh.material_override = _arc_shader_mat
			if _linear_smear_mesh != null:
				_linear_smear_mesh.visible = use_linear_smear
				_linear_smear_mesh.material_override = _arc_shader_mat
		TargetMode.MODEL_OVERLAY:
			hot_reloader.bind_material(_active_shader_path, _body_overlay_mat)
			if _model_mode != ModelMode.ARC_ONLY:
				_set_model_next_pass(active_model, _body_overlay_mat)
			if _slash_arc_mesh != null:
				_slash_arc_mesh.visible = false
			if _spin_arc_mesh != null:
				_spin_arc_mesh.visible = false
			if _linear_smear_mesh != null:
				_linear_smear_mesh.visible = false
		TargetMode.MODEL_REPLACE:
			hot_reloader.bind_material(_active_shader_path, _replace_shader_mat)
			if _model_mode != ModelMode.ARC_ONLY:
				_replace_model_materials(active_model, _replace_shader_mat)
			if _slash_arc_mesh != null:
				_slash_arc_mesh.visible = false
			if _spin_arc_mesh != null:
				_spin_arc_mesh.visible = false
			if _linear_smear_mesh != null:
				_linear_smear_mesh.visible = false
		TargetMode.ATTACK_ARC_ONLY:
			hot_reloader.bind_material(_active_shader_path, _arc_shader_mat)
			if _slash_arc_mesh != null:
				_slash_arc_mesh.visible = (not use_linear_smear and not use_spin_ring)
				_slash_arc_mesh.material_override = _arc_shader_mat
			if _spin_arc_mesh != null:
				_spin_arc_mesh.visible = use_spin_ring
				_spin_arc_mesh.material_override = _arc_shader_mat
			if _linear_smear_mesh != null:
				_linear_smear_mesh.visible = use_linear_smear
				_linear_smear_mesh.material_override = _arc_shader_mat

	_hide_slash_meshes_if_disabled()
	_sync_nature_colors_to_shaders()


func _cache_original_model_materials(root: Node, duplicate_materials: bool = true) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mi: MeshInstance3D = root as MeshInstance3D
		var arr: Array[Material] = []
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var m: Material = mi.get_surface_override_material(i)
				if m == null:
					m = mi.mesh.surface_get_material(i)
				if m != null:
					if duplicate_materials:
						m = m.duplicate() as Material
					mi.set_surface_override_material(i, m)
				arr.append(m)
		_saved_surface_mats[mi.get_instance_id()] = {
			"override": mi.material_override,
			"surfaces": arr,
		}
	for child: Node in root.get_children():
		_cache_original_model_materials(child, duplicate_materials)


func _restore_model_materials(root: Node) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mi: MeshInstance3D = root as MeshInstance3D
		var id: int = mi.get_instance_id()
		if _saved_surface_mats.has(id):
			var rec: Dictionary = _saved_surface_mats[id] as Dictionary
			mi.material_override = rec["override"] as Material
			var surfaces: Array = rec["surfaces"] as Array
			for i: int in range(surfaces.size()):
				var mat: Material = surfaces[i] as Material
				if mat != null:
					mat.next_pass = null
				mi.set_surface_override_material(i, mat)
		elif mi.material_override != null:
			mi.material_override.next_pass = null
	for child: Node in root.get_children():
		_restore_model_materials(child)


func _set_model_next_pass(root: Node, overlay: Material, duplicate_materials: bool = true) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		var mi: MeshInstance3D = root as MeshInstance3D
		if mi.material_override != null:
			mi.material_override.next_pass = overlay
		elif mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_surface_override_material(i)
				if mat == null:
					mat = mi.mesh.surface_get_material(i)
					if mat != null:
						if duplicate_materials:
							mat = mat.duplicate() as Material
						mi.set_surface_override_material(i, mat)
				if mat != null:
					mat.next_pass = overlay
	for child: Node in root.get_children():
		_set_model_next_pass(child, overlay, duplicate_materials)


func _replace_model_materials(root: Node, replacement: Material) -> void:
	if root == null:
		return
	if root is MeshInstance3D:
		(root as MeshInstance3D).material_override = replacement
	for child: Node in root.get_children():
		_replace_model_materials(child, replacement)


func _apply_nature_index(idx: int) -> void:
	if _natures.is_empty():
		return
	_nature_index = clampi(idx, 0, _natures.size() - 1)
	var nat: Nature = _natures[_nature_index]
	if _combat_preview != null:
		_restore_model_materials(_combat_preview.player.shinobi_model)
		_combat_preview.set_nature(nat)
	if nature_renderer != null and _shinobi_instance != null:
		nature_renderer.apply_nature(nat)
		# Refresh cached base mats so target modes keep the updated nature palette!
		_saved_surface_mats.clear()
		_cache_original_model_materials(_shinobi_instance)
		_cache_original_model_materials(_grunt_dummy)
		if _combat_preview != null:
			_cache_original_model_materials(_combat_preview.player.shinobi_model, false)
		_apply_target_mode()
	else:
		_sync_nature_colors_to_shaders()

	for i: int in range(_nature_buttons.size()):
		var btn: Button = _nature_buttons[i]
		btn.modulate = Color(1.15, 1.15, 1.15, 1.0) if i == _nature_index else Color(0.70, 0.72, 0.78, 0.90)


func _sync_nature_colors_to_shaders() -> void:
	var primary: Color = Color(1.0, 0.44, 0.14, 1.0)
	var secondary: Color = Color(1.0, 0.90, 0.56, 1.0)
	if _nature_index >= 0 and _nature_index < _natures.size():
		var nat: Nature = _natures[_nature_index]
		primary = nat.effect_color
		secondary = primary.lightened(0.55)
		if nat.id == &"water":
			secondary = Color(0.74, 0.96, 1.0, 1.0)
		elif nat.id == &"lightning":
			secondary = Color(0.9, 0.84, 1.0, 1.0)  # T-058: Lightning is violet, as on the nature sheet
	for mat: ShaderMaterial in [_body_overlay_mat, _arc_shader_mat, _replace_shader_mat]:
		if mat == null:
			continue
		mat.set_shader_parameter("primary_color", primary)
		mat.set_shader_parameter("secondary_color", secondary)
	if _accent_light != null:
		_accent_light.light_color = primary.lightened(0.18)
	_rebuild_uniform_inspector()


func _play_clip(clip: StringName, restart: bool = true, blend_time: float = 0.06, _start_fraction: float = 0.0) -> void:
	var clip_changed: bool = (_current_clip != clip)
	_current_clip = clip
	_configure_arc_orientation_for_clip(clip)
	var show_arc_target: bool = _attack_slash_enabled and (_target_mode == TargetMode.PAIRED_ATTACK or _target_mode == TargetMode.ATTACK_ARC_ONLY)
	var use_linear_smear: bool = (_active_shader_path == SAKUGA_MAE_GERI_SHADER)
	var use_spin_ring: bool = (show_arc_target and not use_linear_smear and clip == &"light_3")
	if _slash_arc_mesh != null:
		_slash_arc_mesh.visible = (show_arc_target and not use_linear_smear and not use_spin_ring)
	if _spin_arc_mesh != null:
		_spin_arc_mesh.visible = use_spin_ring
	if _anim_player != null and _anim_player.has_animation(clip):
		_anim_player.speed_scale = _playback_speed if _is_playing else 0.0
		_anim_player.play(clip, blend_time)
		# Only call seek(0.0) when replaying the exact same clip; when crossfading to a DIFFERENT
		# clip in a combo chain, NEVER seek() so Godot preserves smooth quaternion SLERP blending!
		if restart and not clip_changed:
			_anim_player.seek(0.0, true)
	_attack_progress = 0.0
	_prev_attack_progress = 0.0
	_play_preview_voice()
	_update_anim_button_highlights()


## The clip picker bypasses PlayerController; audition its vocals without simulating hits.
func _play_preview_voice() -> void:
	if _preview_voice == null or not _is_playing or _model_mode != ModelMode.SHINOBI_MAGE:
		return
	if _review != null and _review.active:
		return
	if _anim_player == null or not _anim_player.has_animation(_current_clip):
		return
	if _current_clip == &"hit":
		_preview_voice.hurt(1.0)
		return
	if _current_clip == &"cast_release":
		_preview_voice.attack()
		return
	for style: TaijutsuStyle in AnimationCatalog.styles():
		for move: TaijutsuMove in style.moves:
			if move.animation == _current_clip:
				_preview_voice.attack()
				return
	for path: String in AnimationCatalog.TOOL_PATHS:
		var tool: NinjaToolDef = load(path) as NinjaToolDef
		for move: TaijutsuMove in [tool.link_move, tool.b_move] + tool.link_combo:
			if move != null and (_current_clip == move.animation or _current_clip == StringName(String(move.animation) + "_start")):
				_preview_voice.attack()
				return
	# Retained attack clip in the catalog, superseded by the shuriken fan in live combat.
	if _current_clip == &"tool_shuriken_slash":
		_preview_voice.attack()


func _configure_arc_orientation_for_clip(clip: StringName) -> void:
	if _slash_arc_pivot == null:
		return
	_slash_arc_pivot.position = Vector3(0.0, 0.98, 0.0)
	_slash_arc_pivot.scale = Vector3.ONE
	var sweep_dir: float = 1.0
	match clip:
		&"light_1":
			# Right-leg Mawashi Geri: crescent smear kisses the extended right boot sweeping right -> left.
			_slash_arc_pivot.rotation_degrees = Vector3(8.0, -32.0, 10.0)
			_slash_arc_pivot.position = Vector3(0.0, 1.12, 0.06)
			sweep_dir = -1.0
		&"light_2":
			# Left-leg Mawashi Geri: mirrored crescent smear kisses the extended left boot sweeping left -> right.
			_slash_arc_pivot.rotation_degrees = Vector3(8.0, 32.0, -10.0)
			_slash_arc_pivot.position = Vector3(0.0, 1.12, 0.06)
			sweep_dir = 1.0
		&"light_3":
			# 360-degree Ushiro Mawashi Geri: smear starts on whip-out (0.44) and kisses extended heel at 0.52!
			_slash_arc_pivot.rotation_degrees = Vector3(6.0, -110.0, 4.0)
			_slash_arc_pivot.position = Vector3(0.0, 1.10, 0.04)
			_slash_arc_pivot.scale = Vector3(1.06, 1.06, 1.06)
			sweep_dir = 1.0
		&"charged_heavy":
			_slash_arc_pivot.rotation_degrees = Vector3(0.0, 0.0, 4.0)
			_slash_arc_pivot.scale = Vector3(1.22, 1.22, 1.22)
		_:
			_slash_arc_pivot.rotation_degrees = Vector3(0.0, 0.0, 0.0)
			_slash_arc_pivot.position.y = 1.12
			_slash_arc_pivot.scale = Vector3(0.86, 0.86, 0.86)
	if _arc_shader_mat != null:
		_arc_shader_mat.set_shader_parameter("sweep_direction", sweep_dir)
		if _active_shader_path == SAKUGA_ROUNDHOUSE_SHADER:
			var imp_start: float = 0.44 if clip == &"light_3" else 0.38
			var imp_end: float = 0.63 if clip == &"light_3" else 0.57
			_arc_shader_mat.set_shader_parameter("impact_start", imp_start)
			_arc_shader_mat.set_shader_parameter("impact_end", imp_end)


func _update_animation_and_attack_progress(delta: float) -> void:
	if _model_mode == ModelMode.SLIMES:
		return
	if _review != null and _review.active:
		return
	if _model_mode == ModelMode.NINJA_TOOLS or _model_mode == ModelMode.VFX_LIBRARY:
		return  # these previews run their own loops; no clip plays
	if _is_combat_mode():
		_update_fluid_attack_progress()
		return
	if _anim_player != null and _anim_player.has_animation(_current_clip):
		var anim: Animation = _anim_player.get_animation(_current_clip)
		var length: float = maxf(anim.length if anim != null else 0.6, 0.05)
		if _is_playing:
			_anim_player.speed_scale = _playback_speed
			# The chosen clip repeats so it can be watched (live combat chains moves for real).
			if not _anim_player.is_playing():
				_play_clip(_current_clip, true)
			else:
				_attack_progress = clampf(_anim_player.current_animation_position / length, 0.0, 1.0)
		else:
			_anim_player.speed_scale = 0.0
	else:
		if _is_playing:
			_attack_progress = fmod(_attack_progress + delta * _playback_speed * 1.15, 1.0)

	if _is_playing and _attack_progress < _prev_attack_progress:
		_play_preview_voice()

	for mat: ShaderMaterial in [_body_overlay_mat, _arc_shader_mat, _replace_shader_mat]:
		if mat != null:
			_combat_preview.player.feedback_profile.apply_ink_style(mat)
		mat.set_shader_parameter("attack_progress", _attack_progress)

	# Trigger grounded floor dust puffs (linear scatter on Mae Geri / Mawashi Geri, circular ring on 360 spin!).
	if _is_playing:
		if _current_clip == &"charged_heavy":
			if _prev_attack_progress < 0.46 and _attack_progress >= 0.46:
				_spawn_foot_dust_burst(Vector3(-0.10, 0.0, -0.06), 7, 1.15)
			if _prev_attack_progress < 0.74 and _attack_progress >= 0.74:
				_spawn_foot_dust_burst(Vector3(0.18, 0.0, 0.08), 6, 0.85)
		elif _current_clip == &"light_1" or _current_clip == &"light_2":
			if _prev_attack_progress < 0.43 and _attack_progress >= 0.43:
				_spawn_foot_dust_burst(Vector3(0.0, 0.0, 0.0), 7, 1.05)
			if _prev_attack_progress < 0.76 and _attack_progress >= 0.76:
				_spawn_foot_dust_burst(Vector3(0.0, 0.0, 0.12), 5, 0.75)
		elif _current_clip == &"light_3":
			if _prev_attack_progress < 0.34 and _attack_progress >= 0.34:
				_spawn_circular_dust_ring(0.55, 8, 0.95)
			if _prev_attack_progress < 0.48 and _attack_progress >= 0.48:
				_spawn_circular_dust_ring(0.85, 12, 1.25)
			if _prev_attack_progress < 0.80 and _attack_progress >= 0.80:
				_spawn_foot_dust_burst(Vector3(0.0, 0.0, 0.0), 6, 0.85)
	_prev_attack_progress = _attack_progress

	if _accent_light != null:
		var is_physical: bool = (
			(_active_shader_path == DEFAULT_ARC_SHADER or _active_shader_path == SAKUGA_MAE_GERI_SHADER or _active_shader_path == SAKUGA_ROUNDHOUSE_SHADER)
			and _target_mode == TargetMode.ATTACK_ARC_ONLY
		)
		if is_physical:
			_accent_light.light_energy = 0.0
		else:
			var pulse: float = sin(_attack_progress * PI)
			_accent_light.light_energy = 1.1 + pulse * 1.85

	if _scrub_slider != null and _is_playing:
		_syncing_scrub = true
		_scrub_slider.value = _attack_progress
		if _scrub_value_lbl != null:
			_scrub_value_lbl.text = "%d%%" % roundi(_attack_progress * 100.0)
		_syncing_scrub = false


func _on_shader_reloaded(res_path: String, _shader: Shader, ts: String) -> void:
	_last_reload_text = "RELOADED %s at %s" % [res_path.get_file(), ts]
	_reload_flash_timer = 1.6
	_sync_nature_colors_to_shaders()
	_update_status_banner_style()
	_rebuild_uniform_inspector()


func _on_shader_reload_failed(res_path: String, reason: String) -> void:
	_last_reload_text = "RELOAD ERROR (%s): %s" % [res_path.get_file(), reason]
	_reload_flash_timer = 0.0
	_update_status_banner_style(true)


func _on_lab_files_changed(paths: PackedStringArray) -> void:
	_shader_files = paths.duplicate()
	_shader_files.append(IMPACT_SHADER)
	for p: String in _shader_files:
		hot_reloader.watch_shader(p)
	_populate_shader_dropdown()


func _toggle_play_pause() -> void:
	_is_playing = not _is_playing
	if _combat_preview != null:
		_combat_preview.playing = _is_playing
		_combat_preview.process_mode = Node.PROCESS_MODE_INHERIT if _is_playing else Node.PROCESS_MODE_DISABLED
		if _is_playing:
			_combat_preview.resume()
	if _play_button != null:
		_play_button.text = "Pause [P]" if _is_playing else "Play [P]"


func _adjust_zoom(delta_size: float) -> void:
	if _profile == null:
		return
	_profile.ortho_size = clampf(_profile.ortho_size + delta_size, 3.2, 18.0)
	if _zoom_slider != null:
		_zoom_slider.set_value_no_signal(_profile.ortho_size)
	if _zoom_value_lbl != null:
		_zoom_value_lbl.text = "%.1f" % _profile.ortho_size


func _cycle_resolution() -> void:
	_res_index = (_res_index + 1) % RESOLUTION_PRESETS.size()
	var res: Vector2i = RESOLUTION_PRESETS[_res_index]
	if _profile != null:
		_profile.native_resolution_enabled = false
		_profile.internal_resolution = res
	if _res_button != null:
		_res_button.text = "%dx%d [F1]" % [res.x, res.y]


func _build_lab_ui() -> void:
	if ui_root == null:
		return

	# Top-center live Hot-Reload status banner.
	_status_banner = PanelContainer.new()
	_status_banner.name = "HotReloadBanner"
	_status_banner.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_status_banner.anchor_left = 0.5
	_status_banner.anchor_right = 0.5
	_status_banner.offset_left = -280.0
	_status_banner.offset_right = 280.0
	_status_banner.offset_top = 14.0
	_status_banner.offset_bottom = 48.0
	_status_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_style = _panel_style(Color(0.06, 0.09, 0.14, 0.90), Color(0.32, 0.72, 0.58, 0.72))
	_status_banner.add_theme_stylebox_override("panel", _status_style)
	ui_root.add_child(_status_banner)

	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.84, 0.98, 0.90, 1.0))
	_status_label.text = "HOT RELOAD ACTIVE  •  " + _last_reload_text
	_status_banner.add_child(_status_label)

	# LEFT SIDEBAR: Model, Nature, Animations, Playback, Camera.
	_left_panel = PanelContainer.new()
	_left_panel.name = "AnimationControlPanel"
	_left_panel.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	_left_panel.offset_left = 16.0
	_left_panel.offset_top = 16.0
	_left_panel.offset_right = 342.0
	_left_panel.offset_bottom = -16.0
	_left_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.07, 0.12, 0.90), Color(0.42, 0.56, 0.82, 0.60)))
	ui_root.add_child(_left_panel)

	var l_margin := _make_margin(12)
	_left_panel.add_child(l_margin)

	var l_scroll := ScrollContainer.new()
	l_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	l_margin.add_child(l_scroll)

	var l_vbox := VBoxContainer.new()
	l_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_vbox.add_theme_constant_override("separation", 7)
	l_scroll.add_child(l_vbox)

	_make_panel_header(l_vbox, "SHADER LAB", true)

	# Mode selector
	var model_row := HBoxContainer.new()
	model_row.add_theme_constant_override("separation", 6)
	l_vbox.add_child(model_row)
	var m_lbl := _make_small_label("Mode")
	m_lbl.custom_minimum_size = Vector2(44.0, 0.0)
	model_row.add_child(m_lbl)
	_model_option = OptionButton.new()
	_model_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_model_option.focus_mode = Control.FOCUS_NONE
	_model_option.add_item("Model · all clips", ModelMode.SHINOBI_MAGE)
	_model_option.add_item("Model · grunt", ModelMode.GRUNT_DUMMY)
	_model_option.add_item("Attack slash arc", ModelMode.ARC_ONLY)
	_model_option.add_item("Combat · live controls", ModelMode.FLUID_COMBAT)
	_model_option.add_item("Combat · jutsu and words", ModelMode.CHAKRA_JUTSU)
	_model_option.add_item("Ninja tools and wire", ModelMode.NINJA_TOOLS)
	_model_option.add_item("Game view · arena HUD", ModelMode.GAME_VIEW)
	_model_option.add_item("Slimes · jelly and motion", ModelMode.SLIMES)
	_model_option.add_item("VFX library · nature materials", ModelMode.VFX_LIBRARY)
	_model_option.item_selected.connect(set_model_mode)
	model_row.add_child(_model_option)
	var player_row := HBoxContainer.new()
	player_row.add_theme_constant_override("separation", 6)
	l_vbox.add_child(player_row)
	var player_label := _make_small_label("Player")
	player_label.custom_minimum_size = Vector2(44.0, 0.0)
	player_row.add_child(player_label)
	_player_model_option = OptionButton.new()
	_player_model_option.name = "PlayerModelOption"
	_player_model_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_player_model_option.focus_mode = Control.FOCUS_NONE
	_player_model_option.add_item("Current Ronin", 0)
	_player_model_option.add_item("TripoSG Ronin (trial)", 1)
	_player_model_option.tooltip_text = "Switch player model in previews and live combat. Shortcut: F8."
	_player_model_option.item_selected.connect(set_player_model)
	player_row.add_child(_player_model_option)
	_review_button = _make_button("Animation review [F2]", Color(0.32, 0.22, 0.08, 0.95))
	_review_button.toggle_mode = true
	_review_button.toggled.connect(set_review_active)
	l_vbox.add_child(_review_button)
	var slime_toggle := CheckButton.new()
	slime_toggle.text = "Slime locomotion"
	slime_toggle.button_pressed = true
	slime_toggle.toggled.connect(func(value: bool) -> void: _slime_motion = 0.8 if value else 0.0)
	l_vbox.add_child(slime_toggle)
	var swipe_toggle := CheckButton.new()
	swipe_toggle.text = "Slime low swipe"
	swipe_toggle.toggled.connect(func(value: bool) -> void:
		_slime_swipe_enabled = value
		_slime_swipe_time = 0.0)
	l_vbox.add_child(swipe_toggle)
	_build_tool_rig_controls(l_vbox)

	# Nature buttons (all 5 natures: Fire, Water, Lightning, Earth, Wind)
	l_vbox.add_child(_make_small_label("Nature  [Tab]"))
	var nat_grid := GridContainer.new()
	nat_grid.columns = 5
	nat_grid.add_theme_constant_override("h_separation", 4)
	l_vbox.add_child(nat_grid)
	_nature_buttons.clear()
	var nat_names: Array[String] = ["Fire", "Water", "Lightning", "Earth", "Wind"]
	var nat_colors: Array[Color] = [
		Color(0.55, 0.22, 0.10, 0.95),
		Color(0.12, 0.34, 0.55, 0.95),
		Color(0.42, 0.24, 0.58, 0.95),
		Color(0.46, 0.34, 0.16, 0.95),
		Color(0.14, 0.42, 0.34, 0.95),
	]
	for i: int in range(nat_names.size()):
		var nb := _make_button(nat_names[i], nat_colors[i])
		nb.add_theme_font_size_override("font_size", 11)
		var captured_i: int = i
		nb.pressed.connect(func() -> void: _apply_nature_index(captured_i))
		nat_grid.add_child(nb)
		_nature_buttons.append(nb)

	_build_words_controls(l_vbox)
	_build_jutsu_mode_controls(l_vbox)
	_build_combat_controls(l_vbox)
	_build_animation_list(_make_fold(l_vbox, "ANIMATIONS", false))
	_build_game_hud()

	var playback: VBoxContainer = _make_fold(l_vbox, "PLAYBACK & CAMERA", false)

	var play_row := HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 6)
	playback.add_child(play_row)
	_play_button = _make_button("Pause [P]", Color(0.16, 0.28, 0.24, 0.95))
	_play_button.pressed.connect(_toggle_play_pause)
	play_row.add_child(_play_button)
	_res_button = _make_button("640x360 [F1]", Color(0.14, 0.20, 0.34, 0.95))
	_res_button.pressed.connect(_cycle_resolution)
	play_row.add_child(_res_button)

	# Speed slider
	var spd_pair := _make_labeled_slider(playback, "Speed", 0.08, 1.5, 0.02, _playback_speed, "%.2fx" % _playback_speed)
	_speed_slider = spd_pair["slider"] as HSlider
	_speed_value_lbl = spd_pair["label"] as Label
	_speed_slider.value_changed.connect(func(v: float) -> void:
		_playback_speed = v
		if _combat_preview != null:
			_combat_preview.speed = v
		_speed_value_lbl.text = "%.2fx" % v
	)

	# Timeline scrubber
	var scrub_pair := _make_labeled_slider(playback, "Timeline", 0.0, 1.0, 0.01, 0.0, "0%")
	_scrub_slider = scrub_pair["slider"] as HSlider
	_scrub_value_lbl = scrub_pair["label"] as Label
	_scrub_slider.value_changed.connect(func(v: float) -> void:
		if _syncing_scrub:
			return
		_is_playing = false
		if _play_button != null:
			_play_button.text = "Play [Space]"
		_attack_progress = v
		_scrub_value_lbl.text = "%d%%" % roundi(v * 100.0)
		if _is_combat_mode():
			_combat_preview.scrub(v)
			_combat_preview.process_mode = Node.PROCESS_MODE_DISABLED
		elif _anim_player != null and _anim_player.has_animation(_current_clip):
			var anim: Animation = _anim_player.get_animation(_current_clip)
			if anim != null:
				_anim_player.play(_current_clip)
				_anim_player.seek(v * anim.length, true)
				_anim_player.speed_scale = 0.0
	)

	# Camera Zoom slider
	var zoom_pair := _make_labeled_slider(playback, "Zoom", 3.2, 16.0, 0.2, _profile.ortho_size, "%.1f" % _profile.ortho_size)
	_zoom_slider = zoom_pair["slider"] as HSlider
	_zoom_value_lbl = zoom_pair["label"] as Label
	_zoom_slider.value_changed.connect(func(v: float) -> void:
		if _profile != null:
			_profile.ortho_size = v
		_zoom_value_lbl.text = "%.1f" % v
	)

	_spin_check = CheckBox.new()
	_spin_check.text = "Auto-Spin Turntable (or Left-Drag)"
	_spin_check.focus_mode = Control.FOCUS_NONE
	_spin_check.add_theme_font_size_override("font_size", 12)
	_spin_check.toggled.connect(func(on: bool) -> void: _auto_spin = on)
	playback.add_child(_spin_check)

	var experiments: VBoxContainer = _make_fold(l_vbox, "LEGACY RENDER EXPERIMENTS", true)
	_experiment_checks.clear()
	for item: Dictionary in EXPERIMENT_TOGGLES:
		var prop_name: String = String(item["prop"])
		var cb := CheckBox.new()
		cb.name = "Exp_%s" % prop_name
		cb.text = String(item["label"])
		cb.button_pressed = bool(_profile.get(prop_name)) if _profile != null else false
		cb.focus_mode = Control.FOCUS_NONE
		cb.add_theme_font_size_override("font_size", 12)
		cb.toggled.connect(func(on: bool) -> void:
			if _profile != null:
				_profile.set(prop_name, on)
		)
		experiments.add_child(cb)
		_experiment_checks[prop_name] = cb

	var ink_controls: VBoxContainer = _make_fold(l_vbox, "INK COMBAT EFFECTS", false)
	var ink_toggle := CheckBox.new()
	ink_toggle.name = "InkBrushworkToggle"
	ink_toggle.text = "Shared ink brushwork"
	ink_toggle.button_pressed = _combat_preview.player.feedback_profile.ink_vfx_enabled
	ink_toggle.toggled.connect(func(on: bool) -> void:
		_combat_preview.player.feedback_profile.ink_vfx_enabled = on
		_vfx_library.rebuild()
	)
	ink_controls.add_child(ink_toggle)
	for entry: Dictionary in [{"prop": "vfx_brush_breakup", "label": "Dry brush", "max": 0.6}, {"prop": "vfx_nature_accent", "label": "Nature accent", "max": 1.0}]:
		var property: String = entry["prop"]
		var pair: Dictionary = _make_labeled_slider(ink_controls, entry["label"], 0.0, entry["max"], 0.01, float(_combat_preview.player.feedback_profile.get(property)), "")
		(pair["slider"] as HSlider).value_changed.connect(func(value: float) -> void:
			_combat_preview.player.feedback_profile.set(property, value)
			(pair["label"] as Label).text = "%.2f" % value
			_vfx_library.rebuild()
		)
	_build_vfx_library_controls(_make_fold(l_vbox, "VFX LIBRARY", false))

	var fx_row := HBoxContainer.new()
	fx_row.add_theme_constant_override("separation", 8)
	experiments.add_child(fx_row)
	var jolt_cb := CheckBox.new()
	jolt_cb.text = "Impact Jolt"
	jolt_cb.button_pressed = _camera_jolt_enabled
	jolt_cb.focus_mode = Control.FOCUS_NONE
	jolt_cb.add_theme_font_size_override("font_size", 12)
	jolt_cb.toggled.connect(func(on: bool) -> void: _camera_jolt_enabled = on)
	fx_row.add_child(jolt_cb)
	var dust_cb := CheckBox.new()
	dust_cb.text = "Foot Dust"
	dust_cb.button_pressed = _foot_dust_enabled
	dust_cb.focus_mode = Control.FOCUS_NONE
	dust_cb.add_theme_font_size_override("font_size", 12)
	dust_cb.toggled.connect(func(on: bool) -> void: _foot_dust_enabled = on)
	fx_row.add_child(dust_cb)
	var slash_cb := CheckBox.new()
	slash_cb.text = "Attack Slash"
	slash_cb.button_pressed = _attack_slash_enabled
	slash_cb.focus_mode = Control.FOCUS_NONE
	slash_cb.add_theme_font_size_override("font_size", 12)
	slash_cb.toggled.connect(func(on: bool) -> void:
		_attack_slash_enabled = on
		_apply_target_mode())
	fx_row.add_child(slash_cb)

	var hint := _make_small_label("[H] or Back: hide panels · [P] pause · [Tab] nature · Alt+drag orbit · wheel zoom · [R] shaders · [G] GLB")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color(0.64, 0.72, 0.86, 0.90))
	l_vbox.add_child(hint)
	_render_preset = OptionButton.new()
	_render_preset.name = "RenderPreset"
	_render_preset.allow_reselect = true
	_render_preset.add_item("Soft cel")
	_render_preset.add_item("Pixel art")
	_render_preset.add_item("Ink print (default)")
	_render_preset.select(2 if _profile.ink_print_enabled else (0 if _profile.light_band_softness > 0.0 else 1))
	_render_preset.item_selected.connect(func(index: int) -> void:
		if index == 2:
			_profile.apply_render_profile(load("res://render/ink_print_visual_style_profile.tres") as VisualStyleProfile)
		else:
			_profile.apply_render_preset(index == 0)
		if _res_button != null:
			_res_button.text = "Native" if index != 1 else "%dx%d [F1]" % [_profile.internal_resolution.x, _profile.internal_resolution.y]
		for key: String in _experiment_checks:
			(_experiment_checks[key] as CheckBox).set_pressed_no_signal(bool(_profile.get(key)))
	)
	l_vbox.add_child(_render_preset)
	if _res_button != null and _profile.native_resolution_enabled:
		_res_button.text = "Native"


	# RIGHT SIDEBAR: Hot-Reload Shader Picker, Target Mode, Live Uniform Inspector.
	_right_panel = PanelContainer.new()
	_right_panel.name = "ShaderInspectorPanel"
	_right_panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	_right_panel.offset_left = -380.0
	_right_panel.offset_top = 16.0
	_right_panel.offset_right = -16.0
	_right_panel.offset_bottom = -16.0
	_right_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.07, 0.12, 0.90), Color(0.42, 0.56, 0.82, 0.60)))
	ui_root.add_child(_right_panel)

	var r_margin := _make_margin(12)
	_right_panel.add_child(r_margin)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 7)
	r_margin.add_child(r_vbox)

	_make_panel_header(r_vbox, "SHADERS", false)
	r_vbox.add_child(_make_small_label("Hot-reload target"))

	_target_option = OptionButton.new()
	_target_option.focus_mode = Control.FOCUS_NONE
	_target_option.fit_to_longest_item = false
	_target_option.clip_text = true
	_target_option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_target_option.custom_minimum_size = Vector2(160.0, 0.0)
	_target_option.add_item("Paired: Body Aura + Attack Arc", TargetMode.PAIRED_ATTACK)
	_target_option.add_item("Model Overlay (next_pass)", TargetMode.MODEL_OVERLAY)
	_target_option.add_item("Model Surface Replace", TargetMode.MODEL_REPLACE)
	_target_option.add_item("Attack Slash Arc Only", TargetMode.ATTACK_ARC_ONLY)
	_target_option.item_selected.connect(set_target_mode)
	r_vbox.add_child(_target_option)

	var sh_row := HBoxContainer.new()
	sh_row.add_theme_constant_override("separation", 6)
	r_vbox.add_child(sh_row)
	_shader_option = OptionButton.new()
	_shader_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shader_option.fit_to_longest_item = false
	_shader_option.clip_text = true
	_shader_option.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_shader_option.custom_minimum_size = Vector2(160.0, 0.0)
	_shader_option.focus_mode = Control.FOCUS_NONE
	_shader_option.item_selected.connect(func(idx: int) -> void:
		if idx >= 0 and idx < _shader_files.size():
			select_shader_path(_shader_files[idx])
	)
	sh_row.add_child(_shader_option)

	var reload_btn := _make_button("Reload [R]", Color(0.16, 0.34, 0.28, 0.95))
	reload_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	reload_btn.pressed.connect(func() -> void:
		if hot_reloader != null:
			hot_reloader.force_reload_all()
	)
	sh_row.add_child(reload_btn)

	_populate_shader_dropdown()

	r_vbox.add_child(HSeparator.new())
	r_vbox.add_child(_make_section_title("LIVE SHADER UNIFORMS"))

	var u_scroll := ScrollContainer.new()
	u_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	u_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	r_vbox.add_child(u_scroll)

	_uniforms_vbox = VBoxContainer.new()
	_uniforms_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_uniforms_vbox.add_theme_constant_override("separation", 6)
	u_scroll.add_child(_uniforms_vbox)

	_rebuild_uniform_inspector()


func _populate_shader_dropdown() -> void:
	if _shader_option == null:
		return
	_shader_option.clear()
	var sel_idx: int = 0
	for i: int in range(_shader_files.size()):
		var p: String = _shader_files[i]
		_shader_option.add_item(p.get_file(), i)
		if p == _active_shader_path:
			sel_idx = i
	if _shader_option.item_count > 0:
		_shader_option.select(sel_idx)


func _rebuild_uniform_inspector() -> void:
	if _uniforms_vbox == null:
		return
	for child: Node in _uniforms_vbox.get_children():
		child.queue_free()

	var mat: ShaderMaterial = get_inspected_material()
	if mat == null or mat.shader == null:
		return

	var params: Array = mat.shader.get_shader_uniform_list(true)
	for p_var: Variant in params:
		var p: Dictionary = p_var as Dictionary
		var uname: String = String(p.get("name", ""))
		if uname.is_empty() or uname in ["attack_progress", "progress"]:
			continue
		var ptype: int = int(p.get("type", TYPE_NIL))
		var hint_str: String = String(p.get("hint_string", ""))
		var cur_val: Variant = mat.get_shader_parameter(uname)
		if cur_val == null:
			cur_val = RenderingServer.shader_get_parameter_default(mat.shader.get_rid(), uname)

		if ptype == TYPE_FLOAT:
			var r: Vector3 = _parse_range_hint(hint_str, 0.0, 5.0, 0.05)
			var fv: float = float(cur_val) if cur_val != null else r.x
			var pair := _make_labeled_slider(_uniforms_vbox, uname, r.x, r.y, r.z, fv, "%.2f" % fv)
			var sl: HSlider = pair["slider"] as HSlider
			var vl: Label = pair["label"] as Label
			sl.value_changed.connect(func(v: float) -> void:
				mat.set_shader_parameter(uname, v)
				vl.text = "%.2f" % v
			)
		elif ptype == TYPE_INT:
			var r_i: Vector3 = _parse_range_hint(hint_str, 0.0, 8.0, 1.0)
			var iv: int = int(cur_val) if cur_val != null else int(r_i.x)
			var pair_i := _make_labeled_slider(_uniforms_vbox, uname, r_i.x, r_i.y, 1.0, float(iv), "%d" % iv)
			var sl_i: HSlider = pair_i["slider"] as HSlider
			var vl_i: Label = pair_i["label"] as Label
			sl_i.value_changed.connect(func(v: float) -> void:
				mat.set_shader_parameter(uname, roundi(v))
				vl_i.text = "%d" % roundi(v)
			)
		elif ptype == TYPE_BOOL:
			var cb := CheckBox.new()
			cb.text = uname
			cb.button_pressed = bool(cur_val) if cur_val != null else false
			cb.focus_mode = Control.FOCUS_NONE
			cb.add_theme_font_size_override("font_size", 12)
			cb.toggled.connect(func(v: bool) -> void: mat.set_shader_parameter(uname, v))
			_uniforms_vbox.add_child(cb)
		elif ptype == TYPE_COLOR:
			var crow := HBoxContainer.new()
			crow.add_theme_constant_override("separation", 8)
			_uniforms_vbox.add_child(crow)
			var clbl := _make_small_label(uname)
			clbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			crow.add_child(clbl)
			var picker := ColorPickerButton.new()
			picker.custom_minimum_size = Vector2(72.0, 24.0)
			picker.color = cur_val as Color if cur_val is Color else Color.WHITE
			picker.color_changed.connect(func(c: Color) -> void: mat.set_shader_parameter(uname, c))
			crow.add_child(picker)


func _parse_range_hint(hint_str: String, def_min: float, def_max: float, def_step: float) -> Vector3:
	var parts: PackedStringArray = hint_str.split(",")
	var lo: float = def_min
	var hi: float = def_max
	var st: float = def_step
	if parts.size() >= 2:
		lo = parts[0].to_float()
		hi = parts[1].to_float()
	if parts.size() >= 3 and parts[2].to_float() > 0.0:
		st = parts[2].to_float()
	else:
		st = maxf((hi - lo) / 100.0, 0.005)
	return Vector3(lo, hi, st)


func _update_anim_button_highlights() -> void:
	for clip_var: Variant in _anim_buttons.keys():
		var clip: StringName = clip_var as StringName
		var btn: Button = _anim_buttons[clip] as Button
		if btn == null:
			continue
		btn.modulate = Color(1.25, 1.18, 0.92, 1.0) if clip == _current_clip else Color(0.76, 0.80, 0.88, 0.92)


func _update_status_banner_style(is_error: bool = false) -> void:
	if _status_label == null or _status_style == null:
		return
	if is_error:
		_status_style.bg_color = Color(0.28, 0.07, 0.08, 0.95)
		_status_style.border_color = Color(0.95, 0.32, 0.32, 0.95)
		_status_label.text = _last_reload_text
		return
	var flash: float = clampf(_reload_flash_timer / 1.6, 0.0, 1.0)
	_status_style.bg_color = Color(0.06, 0.09, 0.14, 0.90).lerp(Color(0.10, 0.34, 0.22, 0.96), flash)
	_status_style.border_color = Color(0.32, 0.72, 0.58, 0.72).lerp(Color(0.42, 1.0, 0.65, 1.0), flash)
	_status_label.text = "HOT RELOAD ACTIVE  •  " + _last_reload_text


func _find_animation_player(node: Node) -> AnimationPlayer:
	if node == null:
		return null
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child: Node in node.get_children():
		var found: AnimationPlayer = _find_animation_player(child)
		if found != null:
			return found
	return null


func _make_margin(pad: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", pad)
	m.add_theme_constant_override("margin_right", pad)
	m.add_theme_constant_override("margin_top", pad)
	m.add_theme_constant_override("margin_bottom", pad)
	return m


func _make_section_title(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.64, 0.80, 1.0, 0.95))
	return lbl


func _make_small_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98, 1.0))
	return lbl


func _make_button(text: String, bg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.focus_mode = Control.FOCUS_NONE
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", Color(0.95, 0.97, 1.0, 1.0))
	btn.add_theme_stylebox_override("normal", _panel_style(bg, Color(0.55, 0.68, 0.90, 0.55)))
	btn.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.14), Color(0.75, 0.88, 1.0, 0.85)))
	return btn


func _make_labeled_slider(parent: Control, label_text: String, lo: float, hi: float, st: float, init_val: float, val_text: String) -> Dictionary:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	parent.add_child(box)

	var row := HBoxContainer.new()
	box.add_child(row)
	var name_lbl := _make_small_label(label_text)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_lbl)
	var val_lbl := _make_small_label(val_text)
	val_lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	row.add_child(val_lbl)

	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = st
	sl.value = clampf(init_val, lo, hi)
	sl.focus_mode = Control.FOCUS_NONE
	box.add_child(sl)
	return {"slider": sl, "label": val_lbl}


func _panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	return sb


func _parse_cli_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--capture-fluid":
			_capture_fluid = true
		if arg == "--capture-tools":
			_capture_tools = true
		if arg == "--capture-vfx":
			_capture_vfx = true
		if arg == "--capture-tool-rig":
			_capture_tool_rig = true
		if arg.begins_with("--capture-tool-clip="):
			_capture_tool_clip = arg.trim_prefix("--capture-tool-clip=").strip_edges()
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=").strip_edges()


func _run_capture_sequence() -> void:
	if _capture_started or _capture_dir.is_empty():
		return
	_capture_started = true
	var abs_dir: String = ProjectSettings.globalize_path(_capture_dir) if _capture_dir.begins_with("res://") else _capture_dir
	DirAccess.make_dir_recursive_absolute(abs_dir)
	if _capture_fluid:
		await _run_fluid_capture_sequence(abs_dir)
		get_tree().quit(0)
		return
	if _capture_tools:
		await _run_tools_capture_sequence(abs_dir)
		get_tree().quit(0)
		return
	if _capture_vfx:
		await _run_vfx_capture_sequence(abs_dir)
		get_tree().quit(0)
		return
	if _capture_tool_rig:
		await _run_tool_rig_capture_sequence(abs_dir)
		get_tree().quit(0)
		return
	if not _capture_tool_clip.is_empty():
		await _run_tool_clip_capture_sequence(abs_dir, _capture_tool_clip)
		get_tree().quit(0)
		return

	_prepare_kick_capture()
	_is_playing = false

	var beats: Array[Dictionary] = [
		{"file": "01_light1_mawashi_r_impact.png", "clip": &"light_1", "t": 0.50, "ring": false},
		{"file": "02_light2_mawashi_l_impact.png", "clip": &"light_2", "t": 0.50, "ring": false},
		{"file": "03_light3_ushiro_back_tuck.png", "clip": &"light_3", "t": 0.41, "ring": true},
		{"file": "04_light3_ushiro_360_impact.png", "clip": &"light_3", "t": 0.52, "ring": true},
	]
	for b: Dictionary in beats:
		var clip_name: StringName = b["clip"] as StringName
		var t_norm: float = float(b["t"])
		_play_clip(clip_name, true)
		_is_playing = false
		_attack_progress = t_norm
		if _anim_player != null and _anim_player.has_animation(clip_name):
			var anim: Animation = _anim_player.get_animation(clip_name)
			if anim != null:
				_anim_player.play(clip_name)
				_anim_player.seek(t_norm * anim.length, true)
				_anim_player.speed_scale = 0.0
		if bool(b["ring"]):
			_spawn_circular_dust_ring(0.75, 10, 0.9)
		else:
			_spawn_foot_dust_burst(Vector3(0.0, 0.0, 0.0), 6, 0.85)
		await _wait_frames(5)
		get_tree().root.get_texture().get_image().save_png(abs_dir.path_join(String(b["file"])))

	print("ShaderLabController: Wind Step light combo capture complete in ", abs_dir)
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await RenderingServer.frame_post_draw


func _is_live_combat() -> bool:
	return _is_combat_mode() and _combat_preview != null and _combat_preview.live_controls

## T-068: the ANIMATIONS list, always visible. One button row per AnimationCatalog section
## (base clips, then each style's moves), plus a GLB reload. Clicking plays the clip on the model.
func _build_animation_list(parent: VBoxContainer) -> void:
	var reload_anim_btn := _make_button("Reload animations from GLB [G]", Color(0.16, 0.28, 0.24, 0.95))
	reload_anim_btn.pressed.connect(reload_animations_from_glb)
	parent.add_child(reload_anim_btn)
	_anim_buttons.clear()
	for section: Dictionary in AnimationCatalog.sections():
		var label := Label.new()
		label.text = String(section["title"])
		label.add_theme_font_size_override("font_size", 11)
		label.modulate = Color(0.72, 0.78, 0.9, 0.9)
		parent.add_child(label)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 4)
		grid.add_theme_constant_override("v_separation", 4)
		parent.add_child(grid)
		var is_base: bool = section["title"] == "Base"
		for clip: StringName in section["clips"]:
			var bg: Color = Color(0.12, 0.15, 0.24, 0.95) if is_base else Color(0.24, 0.16, 0.14, 0.95)
			var ab := _make_button(String(clip), bg)
			ab.add_theme_font_size_override("font_size", 11)
			ab.disabled = _anim_player == null or not _anim_player.has_animation(clip)
			ab.tooltip_text = "" if not ab.disabled else "Not in the GLB yet: re-export the Ronin"
			var captured_clip: StringName = clip
			ab.pressed.connect(func() -> void: play_animation_clip(captured_clip))
			grid.add_child(ab)
			_anim_buttons[clip] = ab


func activate_fluid_combat_preset() -> void:
	model_turntable.rotation.y = 0.0
	_combat_yaw = 0.0
	_combat_preview.player.control_yaw = 0.0
	_auto_spin = false
	_spin_check.set_pressed_no_signal(false)
	_playback_speed = 1.0
	_speed_slider.set_value_no_signal(1.0)
	_speed_value_lbl.text = "1.00x"
	_combat_preview.speed = 1.0
	set_game_speed(1.0)
	_is_playing = true
	_combat_preview.playing = true
	_combat_preview.process_mode = Node.PROCESS_MODE_INHERIT
	set_model_mode(ModelMode.FLUID_COMBAT)
	_combat_preview.set_live_controls(true)
	_live_check.set_pressed_no_signal(true)
	_mixed_check.set_pressed_no_signal(false)
	_select_combat_style(_style_index)
	_combat_preview.reset()
	set_target_mode(TargetMode.ATTACK_ARC_ONLY)
	select_shader_path(DEFAULT_ARC_SHADER)
	_play_button.text = "Pause [P]"

func set_game_speed(value: float) -> void:
	_game_speed = clampf(value, 0.5, 2.0)
	if _combat_preview != null:
		_combat_preview.game_speed = _game_speed
	if _game_speed_slider != null:
		_game_speed_slider.set_value_no_signal(clampf(_game_speed, _game_speed_slider.min_value, _game_speed_slider.max_value))
	if _game_speed_value_lbl != null:
		_game_speed_value_lbl.text = "%.2fx" % _game_speed


func _select_combat_style(index: int) -> void:
	_style_index = clampi(index, 0, STYLE_PATHS.size() - 1)
	_style_option.select(_style_index)
	_combat_preview.set_style(load(STYLE_PATHS[_style_index]) as TaijutsuStyle)
	_move_option.clear()
	_move_option.add_item("Live / light chain")
	for move: TaijutsuMove in _combat_preview.style.moves:
		_move_option.add_item(("Heavy · " if move.input == TaijutsuStyle.ComboInput.HEAVY else "Light · ") + move.display_name)
	_mixed_check.set_pressed_no_signal(false)
	_combat_preview.mixed_loop = false

func _build_combat_controls(parent: VBoxContainer) -> void:
	_combat_controls = VBoxContainer.new()
	_combat_controls.add_theme_constant_override("separation", 6)
	parent.add_child(_combat_controls)
	_combat_controls.add_child(_make_section_title("COMBAT"))
	_style_option = OptionButton.new()
	_style_option.focus_mode = Control.FOCUS_NONE
	_style_option.add_item("Wind Step · Taekwondo inspired")
	_style_option.add_item("Gentle Palm · Baguazhang inspired")
	_style_option.item_selected.connect(_select_combat_style)
	_combat_controls.add_child(_style_option)
	_style_option.hide() # Shared run picker owns the visible style selection.
	var picker := RunPicker.new()
	picker.player = _combat_preview.player
	picker.nature_selected.connect(func(value: Nature) -> void: _apply_nature_index(_natures.find(value)))
	picker.style_selected.connect(func(value: TaijutsuStyle) -> void: _select_combat_style(STYLE_PATHS.find(value.resource_path)))
	_combat_controls.add_child(picker)
	_combat_status = _make_small_label("")
	_combat_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_combat_status.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	_combat_controls.add_child(_combat_status)
	_live_check = CheckBox.new()
	_live_check.text = "Live controls"
	_live_check.focus_mode = Control.FOCUS_NONE
	_live_check.button_pressed = true
	_live_check.toggled.connect(func(value: bool) -> void:
		_combat_preview.set_live_controls(value)
		_mixed_check.set_pressed_no_signal(false)
		_move_option.select(0))
	_combat_controls.add_child(_live_check)
	_move_option = OptionButton.new()
	_move_option.focus_mode = Control.FOCUS_NONE
	_move_option.fit_to_longest_item = false
	_move_option.clip_text = true
	_move_option.item_selected.connect(func(index: int) -> void:
		if index == 0:
			_combat_preview.set_live_controls(true)
			_live_check.set_pressed_no_signal(true)
		else:
			_combat_preview.inspect_move(_combat_preview.style.moves[index - 1])
			_live_check.set_pressed_no_signal(false)
			_mixed_check.set_pressed_no_signal(false))
	_combat_controls.add_child(_move_option)
	var attacks := HBoxContainer.new()
	attacks.add_theme_constant_override("separation", 4)
	_combat_controls.add_child(attacks)
	var light: Button = _make_button("Light [X / LMB]", Color(0.14, 0.25, 0.30))
	light.pressed.connect(func() -> void: _combat_preview.request_attack(false))
	attacks.add_child(light)
	_mixed_check = CheckBox.new()
	_mixed_check.text = "Repeat light chain"
	_mixed_check.focus_mode = Control.FOCUS_NONE
	_mixed_check.toggled.connect(func(value: bool) -> void:
		_combat_preview.set_live_controls(not value)
		_combat_preview.mixed_loop = value
		_live_check.set_pressed_no_signal(not value)
		_move_option.select(0))
	_combat_controls.add_child(_mixed_check)
	var target_ai := CheckBox.new()
	target_ai.text = "Sparring partner attacks"
	target_ai.focus_mode = Control.FOCUS_NONE
	target_ai.toggled.connect(func(value: bool) -> void: _combat_preview.target_attacks = value)
	_combat_controls.add_child(target_ai)
	# T-110: inspect the taijutsu lock cone (amber), half-range circle (cyan) and hit lane (white).
	_reach_check = CheckBox.new()
	_reach_check.text = "Show taijutsu reach"
	_reach_check.tooltip_text = "Amber: 225° lock cone to R · green: 90° front priority cone · cyan: 360° lock circle at R/2 · white: the strike's real hit lane · magenta: 60° throw snap cone · red: locked or snapped enemy"
	_reach_check.focus_mode = Control.FOCUS_NONE
	_reach_check.toggled.connect(func(value: bool) -> void: _combat_preview.set_show_reach(value))
	_combat_controls.add_child(_reach_check)

	var tuning: VBoxContainer = _make_fold(_combat_controls, "COMBAT TUNING", true)
	# T-078: dash smoke and ghost trail (the shared default DashVfxProfile, as in the arena's F2).
	var dash_vfx: DashVfxProfile = preload("res://render/vfx/default_dash_vfx_profile.tres")
	var dash_row := HBoxContainer.new()
	dash_row.add_theme_constant_override("separation", 8)
	tuning.add_child(dash_row)
	for item: Array in [["smoke_enabled", "Dash smoke"], ["ghost_trail_enabled", "Dash ghost trail"]]:
		var prop: String = item[0]
		var dash_cb := CheckBox.new()
		dash_cb.text = item[1]
		dash_cb.button_pressed = bool(dash_vfx.get(prop))
		dash_cb.focus_mode = Control.FOCUS_NONE
		dash_cb.add_theme_font_size_override("font_size", 12)
		dash_cb.toggled.connect(func(on: bool) -> void: dash_vfx.set(prop, on))
		dash_row.add_child(dash_cb)
	var distance: Dictionary = _make_labeled_slider(tuning, "Target range", 0.7, 5.0, 0.05, 1.0, "1.00 m")
	(distance["slider"] as HSlider).value_changed.connect(func(value: float) -> void:
		_combat_preview.set_distance(value)
		(distance["label"] as Label).text = "%.2f m" % value)
	# T-060: global game-speed slider (1.0x..1.35x) for testing faster combat feel (+25% experiment).
	var game_spd: Dictionary = _make_labeled_slider(tuning, "Game speed", 1.0, 1.35, 0.05, _game_speed, "%.2fx" % _game_speed)
	_game_speed_slider = game_spd["slider"] as HSlider
	_game_speed_value_lbl = game_spd["label"] as Label
	_game_speed_slider.value_changed.connect(set_game_speed)
	# T-060: live movement acceleration tuning slider (kept separate from attack lunge momentum).
	var init_accel: float = _combat_preview.player.acceleration if _combat_preview != null and _combat_preview.player != null else 225.0
	var accel_pair: Dictionary = _make_labeled_slider(tuning, "Move acceleration", 35.0, 300.0, 5.0, init_accel, "%.0f" % init_accel)
	_accel_slider = accel_pair["slider"] as HSlider
	_accel_value_lbl = accel_pair["label"] as Label
	_accel_slider.value_changed.connect(func(value: float) -> void:
		if _combat_preview != null and _combat_preview.player != null:
			_combat_preview.player.acceleration = value
		_accel_value_lbl.text = "%.0f" % value)
	_build_run_speed_controls(tuning)
	_build_run_posture_controls(tuning)

	_live_hint =_make_small_label("L-stick / WASD move · A / Space dash · X / LMB light
Y / RMB tool link · B / F tool throw · LB / Q jutsu
Hold RT + R-stick (Shift + arrows) to weave a word")
	_live_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_hint.add_theme_color_override("font_color", Color(0.64, 0.72, 0.86, 0.90))
	_combat_controls.add_child(_live_hint)

## T-114: live run tuning. "Run speed" is the player's ground speed; "Run cadence" is how fast
## the run clip plays at that speed (1.0x = 6 steps/s). The clip is authored planted for
## RUN_AUTHORED_SPEED at 1.0x, so the feet only stay planted when speed = authored speed x
## cadence; the readout says where that is. Lab only: nothing here is saved to the player scene.
const RUN_AUTHORED_SPEED: float = 9.0
const RUN_AUTHORED_STEPS_PER_S: float = 6.0
var _run_speed: float = RUN_AUTHORED_SPEED
var _run_cadence: float = 1.0
var _run_speed_lbl: Label
var _run_cadence_lbl: Label
var _run_plant_lbl: Label


func _build_run_speed_controls(parent: VBoxContainer) -> void:
	var player: PlayerController = _combat_preview.player if _combat_preview != null else null
	if player != null:
		_run_speed = player.move_speed
		_run_cadence = _run_speed / maxf(player.animator.run_cycle_speed, 0.01)
	var spd: Dictionary = _make_labeled_slider(parent, "Run speed", 3.0, 12.0, 0.1, _run_speed, "%.1f m/s" % _run_speed)
	_run_speed_lbl = spd["label"] as Label
	(spd["slider"] as HSlider).value_changed.connect(func(value: float) -> void:
		_run_speed = value
		_apply_run_tuning())
	var cad: Dictionary = _make_labeled_slider(parent, "Run cadence", 0.5, 2.0, 0.05, _run_cadence, "%.2fx" % _run_cadence)
	_run_cadence_lbl = cad["label"] as Label
	(cad["slider"] as HSlider).value_changed.connect(func(value: float) -> void:
		_run_cadence = value
		_apply_run_tuning())
	_run_plant_lbl = _make_small_label("")
	_run_plant_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(_run_plant_lbl)
	_apply_run_tuning()


func _apply_run_tuning() -> void:
	var player: PlayerController = _combat_preview.player if _combat_preview != null else null
	if player != null:
		player.move_speed = _run_speed
		var animator: PlayerAnimator = player.animator
		# Full speed plays the clip at exactly the cadence; slower analog speeds scale down from it.
		animator.run_cycle_speed = _run_speed / maxf(_run_cadence, 0.01)
		animator.run_rate_range.y = maxf(1.45, _run_cadence + 0.05)
	_run_speed_lbl.text = "%.1f m/s" % _run_speed
	_run_cadence_lbl.text = "%.2fx" % _run_cadence
	var planted_at: float = RUN_AUTHORED_SPEED * _run_cadence
	var slide: float = _run_speed - planted_at
	_run_plant_lbl.text = "%.1f steps/s · %.2f m a step · feet planted at %.1f m/s%s" % [
		RUN_AUTHORED_STEPS_PER_S * _run_cadence, _run_speed / (RUN_AUTHORED_STEPS_PER_S * _run_cadence),
		planted_at, "" if absf(slide) < 0.15 else (" (sliding %+.1f m/s)" % slide)]


func _update_combat_ui() -> void:
	if _combat_preview == null or _combat_status == null:
		return
	var player: PlayerController = _combat_preview.player
	var move: TaijutsuMove = player.taijutsu.current_move
	var word_text: String = "none"
	if player.chakra_word.is_active():
		word_text = "%s %.0fs" % [player.chakra_word.active_word.display_name, player.chakra_word.remaining]
	var power_names: PackedStringArray = PackedStringArray()
	for w: ChakraWordDef in player.chakra_word.power_words():
		power_names.append(w.display_name)
	_combat_status.text = "Move: %s · %s
Chakra %.0f · contacts %d
Enhancement: %s · power: %s" % [move.display_name if move != null else "idle", "POSE INSPECTION" if _combat_preview._scrubbed else TaijutsuRouter.Phase.keys()[player.taijutsu.phase], player.chakra_bar.current, _combat_preview.contact_count, word_text, ", ".join(power_names) if not power_names.is_empty() else "none"]

func _physics_process(_delta: float) -> void:
	if _combat_preview == null or not _is_combat_mode():
		return
	var mouse: Vector2 = ui_root.get_global_mouse_position()
	var over_ui: bool = (_left_panel.visible and _left_panel.get_global_rect().has_point(mouse)) or (_right_panel.visible and _right_panel.get_global_rect().has_point(mouse))
	var focus: Control = ui_root.get_viewport().gui_get_focus_owner()
	var clicking: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_action_just_pressed(GameInput.LIGHT) or Input.is_action_just_pressed(GameInput.TOOL_LINK)
	_combat_preview.input_blocked = (over_ui and clicking and not _using_controller) or focus is LineEdit or focus is TextEdit

func _on_combat_move(move: TaijutsuMove) -> void:
	if not _is_combat_mode():
		return
	_current_clip = move.animation
	if _arc_shader_mat != null:
		_arc_shader_mat.set_shader_parameter("impact_start", move.animation_contact)
		_arc_shader_mat.set_shader_parameter("impact_end", move.animation_recovery)

func _on_combat_contact(_event: Dictionary) -> void:
	# Share the watched Shader object without retaining each transient burst material.
	var shader: Shader = hot_reloader.get_shader(IMPACT_SHADER)
	for burst: MeshInstance3D in _combat_preview.player._feedback._bursts:
		var material: ShaderMaterial = burst.material_override as ShaderMaterial
		if material.shader.resource_path == IMPACT_SHADER:
			material.shader = shader

func _update_fluid_attack_progress() -> void:
	_attack_progress = _combat_preview.source_progress()
	var player: PlayerController = _combat_preview.player
	var move: TaijutsuMove = player.taijutsu.current_move
	if _anim_player != null:
		_anim_player.speed_scale = 0.0
	var show_arc: bool = _attack_slash_enabled and move != null and (_target_mode == TargetMode.PAIRED_ATTACK or _target_mode == TargetMode.ATTACK_ARC_ONLY)
	_slash_arc_mesh.visible = show_arc
	_spin_arc_mesh.visible = false
	_linear_smear_mesh.visible = false
	if move != null:
		_slash_arc_pivot.global_position = player.animator.strike_position(move.striking_bone)
		_slash_arc_pivot.global_basis = Basis.looking_at(player._strike_aim, Vector3.UP)
		_slash_arc_pivot.scale = Vector3.ONE * (0.20 if move.contact_family == &"hand" else 0.36)
	for mat: ShaderMaterial in [_body_overlay_mat, _arc_shader_mat, _replace_shader_mat]:
		_combat_preview.player.feedback_profile.apply_ink_style(mat)
		mat.set_shader_parameter("attack_progress", _attack_progress)
		mat.set_shader_parameter("progress", _attack_progress)
	if _scrub_slider != null:
		_syncing_scrub = true
		_scrub_slider.set_value_no_signal(_attack_progress)
		_scrub_value_lbl.text = "%d%%" % roundi(_attack_progress * 100.0)
		_syncing_scrub = false
	_accent_light.global_position = player.global_position + Vector3.UP
	_accent_light.light_energy = 0.5 if player.infusion.is_active() else 0.0

func _orbit_preview(amount: float) -> void:
	if _is_combat_mode():
		_combat_yaw += amount
		_combat_preview.player.control_yaw = _combat_yaw
		(camera_controller as ShaderLabCamera).preview_yaw = _combat_yaw
	else:
		model_turntable.rotation.y += amount


func _build_jutsu_mode_controls(parent: VBoxContainer) -> void:
	_jutsu_controls = VBoxContainer.new()
	_jutsu_controls.add_theme_constant_override("separation", 6)
	_jutsu_controls.visible = false
	parent.add_child(_jutsu_controls)
	var note := _make_small_label("Three sparring partners stand in a cluster for enhancement stacks, spreads and multi-target jutsu.")
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_jutsu_controls.add_child(note)


## T-107: one button per v0.5 chakra word, the same words a weave makes. An enhancement switches
## the player to its nature first; power words are stored for the next jutsu (two at most).
func _build_words_controls(parent: VBoxContainer) -> void:
	_words_controls = _make_fold(parent, "CHAKRA WORDS & JUTSU", false)
	(_words_controls.get_parent() as Control).visible = false
	if _combat_preview == null or _combat_preview.player == null:
		return
	var player: PlayerController = _combat_preview.player
	_words_controls.add_child(_make_small_label("Enhancement, 30 s (switches nature)"))
	var enh_row := HBoxContainer.new()
	enh_row.add_theme_constant_override("separation", 4)
	_words_controls.add_child(enh_row)
	var power_row := HBoxContainer.new()
	power_row.add_theme_constant_override("separation", 4)
	for word: ChakraWordDef in player.chakra_word_library:
		var nature: Nature = _nature_for_word(word)
		if word.is_enhancement() and (word.enhancement == null or nature == null or nature.jutsu == null):
			continue # Earth and Wind have no enhancement yet.
		var bg: Color = Color(0.22, 0.20, 0.14, 0.95)
		if nature != null:
			bg = nature.effect_color.darkened(0.55)
			bg.a = 0.95
		var btn := _make_button(word.display_name, bg)
		btn.add_theme_font_size_override("font_size", 11)
		btn.custom_minimum_size.x = 0.0
		btn.clip_text = true
		btn.tooltip_text = ("%s · %s" % [nature.display_name, word.description]) if nature != null else word.description
		var captured: ChakraWordDef = word
		btn.pressed.connect(func() -> void: apply_lab_word(captured))
		if word.is_enhancement():
			enh_row.add_child(btn)
		elif word.is_power_word():
			power_row.add_child(btn)
	_words_controls.add_child(_make_small_label("Power words (next jutsu)"))
	_words_controls.add_child(power_row)
	var clear_btn := _make_button("Clear", Color(0.20, 0.18, 0.20, 0.95))
	clear_btn.add_theme_font_size_override("font_size", 11)
	clear_btn.pressed.connect(func() -> void: player.chakra_word.clear())
	power_row.add_child(clear_btn)

	var jutsu_row := HBoxContainer.new()
	jutsu_row.add_theme_constant_override("separation", 4)
	_words_controls.add_child(jutsu_row)
	var cast_btn := _make_button("Cast jutsu [LB / Q]", Color(0.16, 0.24, 0.30, 0.95))
	cast_btn.pressed.connect(func() -> void: player.cast_jutsu_slot(0))
	jutsu_row.add_child(cast_btn)
	var fill_btn := _make_button("Fill chakra", Color(0.13, 0.25, 0.28, 0.95))
	fill_btn.pressed.connect(func() -> void: player.chakra_bar.flow(player.chakra_bar.maximum, -1))
	jutsu_row.add_child(fill_btn)
	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 4)
	_words_controls.add_child(test_row)
	var hit_btn := _make_button("Take hit (25)", Color(0.42, 0.16, 0.16, 0.95))
	hit_btn.pressed.connect(func() -> void: _combat_preview.damage_player_for_test(25.0))
	test_row.add_child(hit_btn)
	var reset_btn := _make_button("Reset stage", Color(0.16, 0.24, 0.20, 0.95))
	reset_btn.pressed.connect(func() -> void: _combat_preview.reset())
	test_row.add_child(reset_btn)


## The lab nature a chakra word belongs to (null for generic power words).
func _nature_for_word(word: ChakraWordDef) -> Nature:
	if word == null or word.nature_element == Element.Kind.NONE:
		return null
	for nat: Nature in _natures:
		if nat.element == word.nature_element:
			return nat
	return null


## Activates a chakra word on the lab player as a successful weave would. Returns false when the
## word cannot be applied (for example an enhancement with no nature in the lab).
func apply_lab_word(word: ChakraWordDef) -> bool:
	if word == null or _combat_preview == null or _combat_preview.player == null:
		return false
	var player: PlayerController = _combat_preview.player
	if word.is_enhancement():
		var nat: Nature = _nature_for_word(word)
		if nat == null:
			return false
		if player.nature != nat:
			_apply_nature_index(_natures.find(nat))
	return player.chakra_word.activate(word, player.nature)


## T-107: the arena's CombatHUD, bound to the lab player like ArenaWorld binds it.
func _build_game_hud() -> void:
	if ui_root == null or _combat_preview == null or _combat_preview.player == null:
		return
	_game_hud = COMBAT_HUD_SCENE.instantiate() as CombatHUD
	_game_hud.shader_lab_controls = true
	_game_hud.name = "GameHUD"
	_game_hud.visible = false
	# R reloads shaders in the lab; the HUD's R / F5 respawn belongs to the arena.
	_game_hud.set_process_unhandled_key_input(false)
	ui_root.add_child(_game_hud)
	# Behind the lab panels, so they stay clickable when shown.
	ui_root.move_child(_game_hud, 0)
	_game_hud.bind_player(_combat_preview.player)
	for panel: Control in [_left_panel, _right_panel]:
		if panel != null:
			panel.resized.connect(_update_game_hud_layout)
	_update_game_hud_layout()


func _update_game_hud_layout() -> void:
	if _game_hud == null:
		return
	# The panels grow with their contents, so clear their real edges (never less than the insets).
	var left_edge: float = HUD_LEFT_INSET
	if _left_panel != null:
		left_edge = maxf(left_edge, _left_panel.offset_left + _left_panel.size.x + 8.0)
	var right_edge: float = HUD_RIGHT_INSET
	if _right_panel != null:
		right_edge = maxf(right_edge, -_right_panel.offset_right + _right_panel.size.x + 8.0)
	_game_hud.offset_left = left_edge if _is_left_panel_open() else 0.0
	_game_hud.offset_right = -right_edge if _is_right_panel_open() else 0.0
	# Below the hot-reload banner while the lab panels are shown.
	_game_hud.offset_top = 52.0 if _ui_visible else 0.0
	_game_hud.offset_bottom = 0.0


## A titled section that folds away. Returns the box to add the section's controls to.
func _make_fold(parent: Control, title: String, folded: bool) -> VBoxContainer:
	var fold := FoldableContainer.new()
	fold.title = title
	fold.folded = folded
	fold.focus_mode = Control.FOCUS_NONE
	fold.add_theme_font_size_override("font_size", 12)
	fold.add_theme_color_override("font_color", Color(0.64, 0.80, 1.0, 0.95))
	parent.add_child(fold)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	fold.add_child(box)
	return box


## T-126: controls for the VFX library mode. Shown only in that mode.
func _build_vfx_library_controls(parent: VBoxContainer) -> void:
	_vfx_controls = parent
	parent.add_child(_make_small_label("Columns: chakra, fire, water, lightning.\nRows: orb, smear, hit. Styles are data in data/vfx/."))
	for entry: Dictionary in [{"prop": "heavy_hits", "label": "Heavy hits"}, {"prop": "particles_enabled", "label": "Particles"}, {"prop": "paused", "label": "Pause"}]:
		var property: String = entry["prop"]
		var check := CheckBox.new()
		check.text = entry["label"]
		check.focus_mode = Control.FOCUS_NONE
		check.button_pressed = bool(_vfx_library.get(property))
		check.toggled.connect(func(on: bool) -> void:
			_vfx_library.set(property, on)
			if property == "heavy_hits":
				_vfx_library.rebuild()
		)
		parent.add_child(check)
	var phase: Dictionary = _make_labeled_slider(parent, "Scrub", 0.0, 0.99, 0.01, 0.0, "")
	(phase["slider"] as HSlider).value_changed.connect(func(value: float) -> void:
		_vfx_library.seek(value)
		(phase["label"] as Label).text = "%.2f" % value
	)
	var reload: Button = _make_button("Reload styles from disk", Color(0.14, 0.25, 0.30))
	reload.pressed.connect(_vfx_library.rebuild)
	parent.add_child(reload)
	(parent.get_parent() as Control).visible = false


## T-126: --capture-vfx stills of the VFX library at key beats of the hit loop.
func _run_vfx_capture_sequence(directory: String) -> void:
	set_model_mode(ModelMode.VFX_LIBRARY)
	_ui_visible = false
	if _left_panel != null:
		_left_panel.visible = false
	if _right_panel != null:
		_right_panel.visible = false
	_vfx_library.paused = true
	_vfx_library.particles_enabled = false
	# Let the shaders finish compiling before the first still.
	_vfx_library.seek(0.2)
	await _wait_frames(45)
	for beat: Dictionary in [{"file": "01_glint.png", "t": 0.03}, {"file": "02_snap.png", "t": 0.09}, {"file": "03_full.png", "t": 0.2}, {"file": "04_open.png", "t": 0.33}, {"file": "05_tear.png", "t": 0.45}, {"file": "06_last.png", "t": 0.54}]:
		_vfx_library.seek(float(beat["t"]))
		await _wait_frames(4)
		get_tree().root.get_texture().get_image().save_png(directory.path_join(String(beat["file"])))
	# Real particles: let one loop start, then catch the spray mid-flight.
	_vfx_library.particles_enabled = true
	_vfx_library.paused = false
	_vfx_library.seek(0.97)
	for _i: int in range(240):
		await get_tree().process_frame
		if fposmod(_vfx_library._clock, _vfx_library.loop_seconds) / _vfx_library.loop_seconds > 0.16 and fposmod(_vfx_library._clock, _vfx_library.loop_seconds) / _vfx_library.loop_seconds < 0.5:
			break
	await _wait_frames(1)
	get_tree().root.get_texture().get_image().save_png(directory.path_join("07_particles.png"))
	print("ShaderLabController: VFX library captures complete in ", directory)


## T-094: --capture-tools stills of the Ninja Tools mode at key beats of the wire demo.
func _run_tools_capture_sequence(directory: String) -> void:
	set_model_mode(ModelMode.NINJA_TOOLS)
	_ui_visible = false
	if _left_panel != null:
		_left_panel.visible = false
	if _right_panel != null:
		_right_panel.visible = false
	_profile.ortho_size = 5.0
	_tools_preview.process_mode = Node.PROCESS_MODE_DISABLED
	var beats: Array[Dictionary] = [
		{"file": "01_rack_and_throw.png", "t": 0.7},
		{"file": "02_wrap_before_bite.png", "t": 1.4},
		{"file": "03_bite_whip.png", "t": 1.62},
		{"file": "04_settled.png", "t": 3.3},
		{"file": "05_pull_back.png", "t": 4.1},
	]
	for b: Dictionary in beats:
		_tools_preview.seek(float(b["t"]))
		await _wait_frames(4)
		get_tree().root.get_texture().get_image().save_png(directory.path_join(String(b["file"])))
	print("ShaderLabController: ninja tools captures complete in ", directory)


func _run_fluid_capture_sequence(directory: String) -> void:
	await _wait_frames(12)
	get_tree().root.get_texture().get_image().save_png(directory.path_join("01_live_controls.png"))
	_select_combat_style(1)
	_combat_preview.set_live_controls(false)
	_live_check.set_pressed_no_signal(false)
	_combat_preview.reset()
	_combat_preview.cast_infusion()
	_combat_preview.inspect_move(_combat_preview.style.moves[0])
	_move_option.select(1)
	_combat_preview.scrub(0.42)
	_combat_preview.process_mode = Node.PROCESS_MODE_DISABLED
	_is_playing = false
	_play_button.text = "Play [P]"
	await _wait_frames(5)
	get_tree().root.get_texture().get_image().save_png(directory.path_join("02_gentle_palm_infused.png"))
	_select_combat_style(0)
	_combat_preview.reset()
	_combat_preview.inspect_move(_combat_preview.style.moves[2])
	_move_option.select(3)
	_combat_preview.scrub(0.42)
	_cycle_resolution()
	await _wait_frames(5)
	get_tree().root.get_texture().get_image().save_png(directory.path_join("03_wind_step_320.png"))
	print("ShaderLabController: fluid combat captures complete in ", directory)

func _hide_slash_meshes_if_disabled() -> void:
	if _attack_slash_enabled:
		return
	for mesh: MeshInstance3D in [_slash_arc_mesh, _spin_arc_mesh, _linear_smear_mesh]:
		if mesh != null:
			mesh.visible = false


# --- Animation review mode (T-040) ---------------------------------------------------------

func _setup_review() -> void:
	_review = ShaderLabReview.new()
	_review.name = "AnimationReview"
	add_child(_review)
	_review.setup(_anim_player, load(SHINOBI_GLB_PATH) as PackedScene, model_turntable, ui_root)


## Review mode takes over the Shinobi model's AnimationPlayer; leaving it resumes the lab's own
## playback of the clip being reviewed.
func set_review_active(value: bool) -> void:
	if _review == null:
		return
	if value and _model_mode != ModelMode.SHINOBI_MAGE:
		set_model_mode(ModelMode.SHINOBI_MAGE)
	if value and _anim_player != null and _anim_player.has_animation(_current_clip):
		_review.clip = _current_clip
	_review.set_active(value)
	# The review panel takes the shader panel's place, and the attack effects are hidden so
	# only the body is judged. Leaving review restores both.
	_refresh_panels()
	for vfx: Node3D in [_slash_arc_pivot, _linear_smear_mesh, _dust_root]:
		if vfx != null:
			vfx.visible = not value
	if not value:
		_apply_target_mode()
		_play_clip(_review.clip if _anim_player != null and _anim_player.has_animation(_review.clip) else _current_clip, true)
	if _review_button != null and _review_button.button_pressed != value:
		_review_button.set_pressed_no_signal(value)


func review() -> ShaderLabReview:
	return _review


# ------------------------------------------------------------------------- T-095 tool rig


## T-120: giant shuriken dropped from play for now.
const TOOL_RIG_IDS: Array[StringName] = [&"", &"kunai", &"shuriken", &"sword"]


## Tool row under the model picker: which tool the Ronin carries, drawn or carried, and the grip.
func _build_tool_rig_controls(parent: VBoxContainer) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	parent.add_child(row)
	var lbl := _make_small_label("Tool:")
	lbl.custom_minimum_size = Vector2(62.0, 0.0)
	row.add_child(lbl)
	_tool_option = OptionButton.new()
	_tool_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tool_option.focus_mode = Control.FOCUS_NONE
	for id: StringName in TOOL_RIG_IDS:
		_tool_option.add_item("None" if id == &"" else String(id).capitalize())
	_tool_option.item_selected.connect(func(i: int) -> void: set_lab_tool(TOOL_RIG_IDS[i], _tool_drawn_check.button_pressed))
	row.add_child(_tool_option)
	_tool_drawn_check = CheckBox.new()
	_tool_drawn_check.text = "Drawn"
	_tool_drawn_check.focus_mode = Control.FOCUS_NONE
	_tool_drawn_check.toggled.connect(func(on: bool) -> void: set_lab_tool(TOOL_RIG_IDS[_tool_option.selected], on))
	row.add_child(_tool_drawn_check)
	_tool_grip_option = OptionButton.new()
	_tool_grip_option.focus_mode = Control.FOCUS_NONE
	_tool_grip_option.item_selected.connect(func(i: int) -> void: _set_lab_grip(StringName(_tool_grip_option.get_item_text(i))))
	row.add_child(_tool_grip_option)


## Show `tool_id` on the Ronin (`&""` for none), in hand or carried. Every clip keeps playing.
func set_lab_tool(tool_id: StringName, drawn: bool) -> void:
	if _tool_mount == null:
		return
	if _tool_mount.equipped() != tool_id:
		_tool_mount.equip(tool_id)
	if drawn:
		_tool_mount.draw_all()
	else:
		_tool_mount.stow_all()
	if _tool_option != null:
		_tool_option.select(maxi(TOOL_RIG_IDS.find(tool_id), 0))
		_tool_drawn_check.set_pressed_no_signal(drawn)
		_tool_grip_option.clear()
		var ids: Array[StringName] = _tool_mount.piece_ids()
		if not ids.is_empty():
			var piece: ToolPiece = _tool_mount.rig.piece(ids[0])
			for g: ToolGrip in piece.grips:
				_tool_grip_option.add_item(String(g.grip_name))
		_tool_grip_option.visible = _tool_grip_option.item_count > 1


func _set_lab_grip(grip_name: StringName) -> void:
	if _tool_mount == null:
		return
	for id: StringName in _tool_mount.piece_ids():
		if _tool_mount.rig.piece(id).grip(grip_name).grip_name == grip_name:
			_tool_mount.set_grip(id, grip_name)


## T-095: --capture-tool-rig stills: every tool carried (back and front three-quarter) and drawn
## (idle, a kick, the run), plus the kunai's reverse grip.
func _run_tool_rig_capture_sequence(directory: String) -> void:
	_prepare_kick_capture()
	_ui_visible = false
	if _left_panel != null:
		_left_panel.visible = false
	if _right_panel != null:
		_right_panel.visible = false
	_profile.ortho_size = 2.2
	var shots: Array[Dictionary] = []
	for id: StringName in TOOL_RIG_IDS:
		if id == &"":
			continue
		shots.append({"tool": id, "drawn": false, "clip": &"idle", "t": 0.0, "yaw": 150.0, "file": "%s_carried_back.png" % id})
		shots.append({"tool": id, "drawn": false, "clip": &"idle", "t": 0.0, "yaw": -40.0, "file": "%s_carried_front.png" % id})
		shots.append({"tool": id, "drawn": true, "clip": &"idle", "t": 0.3, "yaw": -40.0, "file": "%s_drawn_idle.png" % id})
		shots.append({"tool": id, "drawn": true, "clip": &"idle", "t": 0.3, "yaw": 60.0, "file": "%s_drawn_idle_side.png" % id})
		shots.append({"tool": id, "drawn": true, "clip": &"light_1", "t": 0.5, "yaw": -34.0, "file": "%s_drawn_light1.png" % id})
		shots.append({"tool": id, "drawn": true, "clip": &"run", "t": 0.3, "yaw": 80.0, "file": "%s_drawn_run.png" % id})
	shots.append({"tool": &"kunai", "drawn": true, "grip": &"reverse", "clip": &"idle", "t": 0.3, "yaw": -40.0, "file": "kunai_reverse_idle.png"})
	for shot: Dictionary in shots:
		set_lab_tool(shot["tool"] as StringName, bool(shot["drawn"]))
		if shot.has("grip"):
			_set_lab_grip(shot["grip"] as StringName)
		var clip: StringName = shot["clip"] as StringName
		_play_clip(clip, true)
		_is_playing = false
		if _anim_player != null and _anim_player.has_animation(clip):
			_anim_player.play(clip)
			_anim_player.seek(float(shot["t"]) * _anim_player.get_animation(clip).length, true)
			_anim_player.speed_scale = 0.0
		if model_turntable != null:
			model_turntable.rotation.y = deg_to_rad(float(shot["yaw"]))
		var grip_mod: GripPoseModifier = _tool_mount.grip_modifier()
		if grip_mod != null:
			grip_mod.blend_time = 0.0001
		await _wait_frames(6)
		var img: Image = get_tree().root.get_texture().get_image()
		var w: int = img.get_width()
		var h: int = img.get_height()
		img.get_region(Rect2i(w / 4, 0, w / 2, h)).save_png(directory.path_join(String(shot["file"])))
	print("ShaderLabController: tool rig captures complete in ", directory)


## T-096: stills of a tool clip with its tool drawn, from the side and a front three-quarter, at
## eight beats. `spec` is "<clip>,<tool id>[,<grip>]".
func _run_tool_clip_capture_sequence(directory: String, spec: String) -> void:
	var parts: PackedStringArray = spec.split(",")
	var clip := StringName(parts[0])
	_prepare_kick_capture()
	_ui_visible = false
	if _left_panel != null:
		_left_panel.visible = false
	if _right_panel != null:
		_right_panel.visible = false
	_profile.ortho_size = 2.4
	set_lab_tool(StringName(parts[1]) if parts.size() > 1 else &"", true)
	if parts.size() > 2:
		_set_lab_grip(StringName(parts[2]))
	var grip_mod: GripPoseModifier = _tool_mount.grip_modifier()
	if grip_mod != null:
		grip_mod.blend_time = 0.0001
	if _anim_player == null or not _anim_player.has_animation(clip):
		push_error("ShaderLabController: no clip %s" % clip)
		return
	var length: float = _anim_player.get_animation(clip).length
	for view: Dictionary in [{"name": "side", "yaw": -90.0}, {"name": "front", "yaw": -35.0}]:
		for t: float in [0.0, 0.15, 0.26, 0.3, 0.34, 0.45, 0.65, 0.85]:
			_play_clip(clip, true)
			_is_playing = false
			_anim_player.play(clip)
			_anim_player.seek(t * length, true)
			_anim_player.speed_scale = 0.0
			if model_turntable != null:
				model_turntable.rotation.y = deg_to_rad(float(view["yaw"]))
			await _wait_frames(5)
			var img: Image = get_tree().root.get_texture().get_image()
			var w: int = img.get_width()
			var h: int = img.get_height()
			img.get_region(Rect2i(w / 4, 0, w / 2, h)).save_png(directory.path_join("%s_%s_%02d.png" % [clip, view["name"], int(t * 100.0)]))
	print("ShaderLabController: tool clip captures complete in ", directory)


func _setup_soft_cel_courtyard() -> void:
	var courtyard := SoftCelCourtyard.new()
	courtyard.name = "SoftCelCourtyard"
	courtyard.courtyard_size = Vector2(20.0, 14.0)
	var legacy: Array[Node3D] = [get_node("Stage/Dais") as Node3D, get_node("Stage/RimFillLight") as Node3D, get_node("Fireflies") as Node3D]
	courtyard.setup(_profile, legacy)
	add_child(courtyard)


func _setup_slime_preview() -> void:
	_slime_stage = Node3D.new()
	_slime_stage.name = "SlimePreview"
	model_turntable.add_child(_slime_stage)
	var colors: Array[String] = ["green", "red", "blue"]
	for index: int in range(colors.size()):
		var slime := SlimeVisual.new()
		_slime_stage.add_child(slime)
		slime.position.x = (float(index) - 1.0) * 1.6
		slime.build(load("res://data/enemies/slime/%s.tres" % colors[index]) as SlimeVisualProfile)
		slime.phase = float(index) * 1.2
		_slime_previews.append(slime)
		var warning := SlimeSwipeWarning.new()
		_slime_stage.add_child(warning)
		warning.position.x = slime.position.x
		warning.build(_slime_attack)
		_slime_warnings.append(warning)
	_slime_stage.hide()


func _update_slime_swipe_preview(delta: float) -> void:
	_slime_swipe_time += delta
	var phase: EnemyAttackPose.Phase = EnemyAttackPose.Phase.NONE
	var progress: float = 0.0
	if _slime_swipe_enabled:
		var time: float = fmod(_slime_swipe_time, _slime_attack.telegraph_time + _slime_attack.attack_active_time + _slime_attack.attack_recovery)
		if time < _slime_attack.telegraph_time:
			phase = EnemyAttackPose.Phase.WINDUP
			progress = time / _slime_attack.telegraph_time
		elif time < _slime_attack.telegraph_time + _slime_attack.attack_active_time:
			phase = EnemyAttackPose.Phase.ACTIVE
			progress = (time - _slime_attack.telegraph_time) / _slime_attack.attack_active_time
		else:
			phase = EnemyAttackPose.Phase.RECOVERY
			progress = (time - _slime_attack.telegraph_time - _slime_attack.attack_active_time) / _slime_attack.attack_recovery
	for index: int in range(_slime_previews.size()):
		var slime: SlimeVisual = _slime_previews[index]
		slime.advance(delta, 0.0 if _slime_swipe_enabled else _slime_motion, 0.0, slime.profile.body_color)
		slime.set_swipe(_slime_attack, phase, progress)
		_slime_warnings[index].sample(phase, progress)

## T-131: live run posture tuning. Edits the shared RunPostureProfile the player scene loads, for
## this session only; copy numbers you like into data/movement/run_posture.tres.
func _build_run_posture_controls(parent: VBoxContainer) -> void:
	var profile: RunPostureProfile = preload("res://data/movement/run_posture.tres")
	var posture: VBoxContainer = _make_fold(parent, "RUN POSTURE", false)
	var on := CheckBox.new()
	on.text = "Lean into steering"
	on.button_pressed = profile.enabled
	on.focus_mode = Control.FOCUS_NONE
	on.add_theme_font_size_override("font_size", 12)
	on.toggled.connect(func(value: bool) -> void: profile.enabled = value)
	posture.add_child(on)
	# T-134: what the layer is doing right now, for tuning by eye and by number.
	var readout: Label = _make_small_label("")
	readout.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	posture.add_child(readout)
	get_tree().process_frame.connect(func() -> void:
		if not is_instance_valid(readout) or not readout.is_visible_in_tree():
			return
		var player: PlayerController = _combat_preview.player if _combat_preview != null else null
		var layer: RunPosture = player.get_node_or_null(^"RunPosture") as RunPosture if player != null else null
		readout.text = layer.readout() if layer != null else "")
	# [property, label, min, max, step, value format]
	var rows: Array[Array] = [
		["bank_degrees", "Bank into a cut", 0.0, 40.0, 0.5, "%.1f°"],
		["brake_degrees", "Rear up on a stop", 0.0, 40.0, 0.5, "%.1f°"],
		["launch_degrees", "Plunge on a start", 0.0, 40.0, 0.5, "%.1f°"],
		["max_degrees", "Lean limit", 5.0, 60.0, 0.5, "%.1f°"],
		["settle_hz", "Spring speed", 0.5, 8.0, 0.05, "%.2f Hz"],
		["damping_ratio", "Damping (1 = no overshoot)", 0.2, 1.0, 0.01, "%.2f"],
		["hips_share", "Whole-body tip (rest bends the spine)", 0.0, 1.0, 0.01, "%.2f"],
		["head_level", "Head stays level", 0.0, 1.0, 0.01, "%.2f"],
		# T-132
		["turn_follow_time", "Turn follow-through (0 = off)", 0.0, 0.25, 0.005, "%.3f s"],
		["head_lead", "Head leads the turn", 0.0, 1.0, 0.01, "%.2f"],
		["chest_lead", "Chest leads the turn", 0.0, 1.0, 0.01, "%.2f"],
		["slow_upright_degrees", "Stand up when slow", 0.0, 45.0, 0.5, "%.1f°"],
		["fast_lean_degrees", "Lean when faster than 9 m/s", 0.0, 45.0, 0.5, "%.1f°"],
		# T-133
		["stride_share", "Stride takes this share of speed (0 = off)", 0.0, 1.0, 0.01, "%.2f"],
		["stride_hips_drop", "Hips sink on a long stride", 0.0, 0.8, 0.01, "%.2f m"],
		# T-134
		["stride_slew", "Stride eases at (0 = instant)", 0.0, 30.0, 0.5, "%.1f /s"],
	]
	for row: Array in rows:
		var prop: String = row[0]
		var text: String = row[5]
		var value: float = float(profile.get(prop))
		var pair: Dictionary = _make_labeled_slider(posture, row[1], row[2], row[3], row[4], value, text % value)
		(pair["slider"] as HSlider).value_changed.connect(func(changed: float) -> void:
			profile.set(prop, changed)
			(pair["label"] as Label).text = text % changed)
