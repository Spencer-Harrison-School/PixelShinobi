class_name ArenaMainController
extends Node3D
## Unifies all Milestone 1 systems into one playable combat arena:
## - PixelRenderController (640x360 / 320x180 nearest integer upscale + native UILayer)
## - PixelCameraController (35° fixed ortho snapped camera following RoomCameraRig)
## - EnvironmentLightingController + EdgePass (Phase 2-4 stylized rendering)
## - PlayerController (Wind Step taijutsu + T-018 animations + overhead weave + jutsu)
## - EncounterDirector spawning stylized Grunt waves
## - CombatHUD (T-023, signal-driven)

const NATURE_PATHS: Array[String] = [
	"res://data/natures/ember.tres",
	"res://data/natures/tide.tres",
	"res://data/natures/spark.tres",
]

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var lighting_controller: EnvironmentLightingController
@export var edge_pass: EdgePass
@export var player: PlayerController
@export var encounter_director: EncounterDirector
@export var combat_hud: CombatHUD
@export var door: RoomDoor

var _profile: VisualStyleProfile
var _natures: Array[Nature] = []
var _nature_index: int = 0
var _low_res: bool = false
var _capture_dir: String = ""
var _capture_started: bool = false


func _ready() -> void:
	_parse_cli_args()
	_setup_profile()
	_load_natures()

	if encounter_director != null and door != null:
		if not encounter_director.lock_changed.is_connected(door.set_locked):
			encounter_director.lock_changed.connect(door.set_locked)
	if player != null and player.jutsu_spawner != null:
		player.jutsu_spawner.world = self
	if player != null:
		player.apply_style_profile(_profile)
		if not _natures.is_empty():
			player.set_nature(_natures[0])
	if combat_hud != null:
		combat_hud.bind_player(player)
		combat_hud.bind_encounter(encounter_director)

	if lighting_controller != null:
		lighting_controller.apply_profile()
	if edge_pass != null:
		edge_pass.apply_profile()

	if not _capture_dir.is_empty():
		call_deferred("_run_capture_sequence")


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	match key_event.keycode:
		KEY_TAB:
			_cycle_nature()
		KEY_F1:
			_toggle_resolution()
		KEY_F5:
			get_tree().reload_current_scene()


func _setup_profile() -> void:
	var base: VisualStyleProfile = render_controller.style_profile if render_controller != null else null
	_profile = base.duplicate() as VisualStyleProfile if base != null else VisualStyleProfile.new()
	_profile.camera_pitch_degrees = 35.0
	_profile.ortho_size = 18.0
	_profile.internal_resolution = Vector2i(640, 360)

	if render_controller != null:
		render_controller.style_profile = _profile
	if camera_controller != null:
		camera_controller.style_profile = _profile
	if lighting_controller != null:
		lighting_controller.style_profile = _profile
	if edge_pass != null:
		edge_pass.style_profile = _profile


func _load_natures() -> void:
	_natures.clear()
	for path: String in NATURE_PATHS:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Nature:
				_natures.append(res as Nature)


func _cycle_nature() -> void:
	if _natures.is_empty() or player == null:
		return
	_nature_index = (_nature_index + 1) % _natures.size()
	player.set_nature(_natures[_nature_index])


func _toggle_resolution() -> void:
	_low_res = not _low_res
	if _profile != null:
		_profile.internal_resolution = Vector2i(320, 180) if _low_res else Vector2i(640, 360)


func _parse_cli_args() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			_capture_dir = arg.trim_prefix("--capture-dir=").strip_edges()


func _run_capture_sequence() -> void:
	if _capture_started or _capture_dir.is_empty() or player == null:
		return
	_capture_started = true

	var abs_dir: String = ProjectSettings.globalize_path(_capture_dir) if _capture_dir.begins_with("res://") else _capture_dir
	DirAccess.make_dir_recursive_absolute(abs_dir)
	player.enable_player_input = false

	# Let wave 1 spawn and settle.
	await _wait_frames(8)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("01_arena_idle_640x360.png"))

	# Trigger a Wind Step basic attack + slash VFX.
	player.aim = Vector3(0.7, 0.0, 0.7).normalized()
	player.trigger_light_attack()
	await _wait_frames(5)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("02_arena_attack_animation.png"))

	# Trigger overhead weave + sign trail above the Shinobi Mage's head + HUD sign trail.
	player.taijutsu.cancel_all()
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	if combat_hud != null:
		combat_hud.on_weave_started(WeaveResult.Mode.SINGLE)
		combat_hud.on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
		combat_hud.on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	await _wait_frames(8)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("03_arena_overhead_weave_640x360.png"))

	# Verify 320x180 readability with Tide nature + native HUD.
	_cycle_nature()
	_toggle_resolution()
	await _wait_frames(5)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("04_arena_tide_320x180.png"))

	print("ArenaMainController: Capture complete in ", abs_dir)
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await RenderingServer.frame_post_draw
