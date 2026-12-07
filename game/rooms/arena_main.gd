class_name ArenaMainController
extends Node3D
## Unifies all Milestone 1 combat systems and T-026 atmospheric rendering features:
## - PixelRenderController (640x360 / 320x180 nearest integer upscale + native UILayer)
## - PixelCameraController (45° fixed ortho snapped camera following RoomCameraRig)
## - EnvironmentLightingController + EdgePass + ArenaShowcaseProps (SSAO, SDFGI+SSIL,
##   baked probes/bounce, dynamic 3D shadows, SSR, wet stone reflections, volumetric fog
##   + magical mist FogVolumes, stylized water canals, screen-space distortion, bloom, hue shift)
## - PlayerController (Gentle Palm taijutsu + T-018 animations + overhead weave + jutsu)
## - EncounterDirector spawning stylized Grunt waves
## - CombatHUD (T-023) + VisualSettingsPanel ([F2] live feature toggles)

const NATURE_PATHS: Array[String] = [
	"res://data/natures/fire.tres",
	"res://data/natures/water.tres",
	"res://data/natures/lightning.tres",
]

@export var render_controller: PixelRenderController
@export var camera_controller: PixelCameraController
@export var lighting_controller: EnvironmentLightingController
@export var edge_pass: EdgePass
@export var showcase_props: ArenaShowcaseProps
@export var player: PlayerController
@export var encounter_director: EncounterDirector
@export var combat_hud: CombatHUD
@export var visual_settings_panel: VisualSettingsPanel
@export var door: RoomDoor
@export var music_player: AdaptiveMusicPlayer

const RESOLUTION_PRESETS: Array[Vector2i] = [
	Vector2i(960, 540),
	Vector2i(640, 360),
	Vector2i(480, 270),
	Vector2i(320, 180),
]

var _profile: VisualStyleProfile
var _natures: Array[Nature] = []
var _nature_index: int = 0
var _enemies_frozen: bool = false
var _capture_dir: String = ""
var _capture_started: bool = false


func _ready() -> void:
	_parse_cli_args()
	_setup_profile()
	_bind_showcase_roots()
	_setup_soft_cel_courtyard()
	if camera_controller is ThirdPersonCamera:
		(camera_controller as ThirdPersonCamera).follow_target = player
	_load_natures()

	if encounter_director != null and door != null:
		if not encounter_director.lock_changed.is_connected(door.set_locked):
			encounter_director.lock_changed.connect(door.set_locked)
	if encounter_director != null:
		if not encounter_director.wave_started.is_connected(_on_wave_started):
			encounter_director.wave_started.connect(_on_wave_started)

	if player != null and player.jutsu_spawner != null:
		player.jutsu_spawner.world = self
	if player != null:
		player.apply_style_profile(_profile)
		if not _natures.is_empty():
			player.set_nature(_natures[0])
	if combat_hud != null:
		combat_hud.bind_player(player)
		combat_hud.bind_encounter(encounter_director)
		combat_hud.respawn_requested.connect(_on_respawn_requested)
	if music_player != null:
		music_player.bind_player(player)
		music_player.bind_encounter(encounter_director)
	if visual_settings_panel != null:
		visual_settings_panel.bind_profile(_profile)
		if not visual_settings_panel.freeze_enemies_toggled.is_connected(_on_freeze_enemies_toggled):
			visual_settings_panel.freeze_enemies_toggled.connect(_on_freeze_enemies_toggled)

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
		KEY_F2:
			if visual_settings_panel != null:
				visual_settings_panel.toggle_panel()
		KEY_M:
			if music_player != null:
				music_player.toggle_muted()


func _on_respawn_requested() -> void:
	get_tree().reload_current_scene()


func _setup_profile() -> void:
	var base: VisualStyleProfile = render_controller.style_profile if render_controller != null else null
	_profile = base.duplicate() as VisualStyleProfile if base != null else VisualStyleProfile.new()
	_profile.camera_pitch_degrees = 45.0
	_profile.ortho_size = 11.0
	_profile.internal_resolution = Vector2i(960, 540)

	if render_controller != null:
		render_controller.style_profile = _profile
	if camera_controller != null:
		camera_controller.style_profile = _profile
	if lighting_controller != null:
		lighting_controller.style_profile = _profile
	if edge_pass != null:
		edge_pass.style_profile = _profile


func _bind_showcase_roots() -> void:
	if lighting_controller == null or showcase_props == null:
		return
	lighting_controller.local_lights_root = showcase_props.local_lights_root
	lighting_controller.baked_lighting_root = showcase_props.baked_lighting_root
	lighting_controller.volumetric_mist_root = showcase_props.volumetric_mist_root
	lighting_controller.distortion_root = showcase_props.distortion_root
	lighting_controller.water_root = showcase_props.water_root


func _on_wave_started(_wave_index: int, _count: int) -> void:
	# Re-sync newly spawned enemies' stylized materials and contact shadows to the live profile.
	if lighting_controller != null:
		lighting_controller.call_deferred("apply_profile")
	if _enemies_frozen:
		call_deferred("_apply_enemy_freeze_state")


func _on_freeze_enemies_toggled(frozen: bool) -> void:
	_enemies_frozen = frozen
	_apply_enemy_freeze_state()


func _apply_enemy_freeze_state() -> void:
	if encounter_director == null:
		return
	for child: Node in encounter_director.get_children():
		if child is CharacterBody3D:
			child.set_physics_process(not _enemies_frozen)
			child.set_process(not _enemies_frozen)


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
	if _profile == null:
		return
	_profile.native_resolution_enabled = false
	var cur: Vector2i = _profile.internal_resolution
	var next_idx: int = 0
	for i: int in range(RESOLUTION_PRESETS.size()):
		if RESOLUTION_PRESETS[i] == cur:
			next_idx = (i + 1) % RESOLUTION_PRESETS.size()
			break
	_profile.internal_resolution = RESOLUTION_PRESETS[next_idx]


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

	# Freeze enemies once wave 1 spawns so A/B visual comparisons stay pixel-aligned.
	await _wait_frames(8)
	_on_freeze_enemies_toggled(true)
	await _wait_frames(10)

	# 1. All visual techniques ON (full twilight atmospheric showcase).
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("01_all_effects_on_640x360.png"))

	# 2. All visual toggles OFF (flat neutral baseline for unmistakable before/after proof).
	if visual_settings_panel != null:
		visual_settings_panel.set_all_enabled(false)
	await _wait_frames(8)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("02_all_effects_off_flat.png"))

	# 3. Restore all ON, then turn Hue-Shifted Illumination OFF.
	if visual_settings_panel != null:
		visual_settings_panel.set_all_enabled(true)
		visual_settings_panel.set_toggle("hue_shift_enabled", false)
	await _wait_frames(8)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("03_hue_shift_off.png"))

	# 4. Restore Hue Shift, turn SSR + Wet Surface Reflections OFF.
	if visual_settings_panel != null:
		visual_settings_panel.set_toggle("hue_shift_enabled", true)
		visual_settings_panel.set_toggle("ssr_enabled", false)
		visual_settings_panel.set_toggle("wet_surfaces_enabled", false)
	await _wait_frames(8)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("04_ssr_wet_off.png"))

	# 5. Restore SSR + Wet, turn Volumetric Fog/Mist + Water OFF.
	if visual_settings_panel != null:
		visual_settings_panel.set_toggle("ssr_enabled", true)
		visual_settings_panel.set_toggle("wet_surfaces_enabled", true)
		visual_settings_panel.set_toggle("volumetric_fog_enabled", false)
		visual_settings_panel.set_toggle("water_enabled", false)
	await _wait_frames(8)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("05_volumetric_water_off.png"))

	# 6. Restore everything ON + open [F2] Visual Settings Panel + trigger overhead weave.
	if visual_settings_panel != null:
		visual_settings_panel.set_all_enabled(true)
		visual_settings_panel.set_panel_open(true)
	player._on_weave_started(WeaveResult.Mode.SINGLE)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
	player._on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	if combat_hud != null:
		combat_hud.on_weave_started(WeaveResult.Mode.SINGLE)
		combat_hud.on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.UP)
		combat_hud.on_weave_sign_added(WeaveInput.Hand.RIGHT, Sign.RIGHT)
	await _wait_frames(10)
	get_tree().root.get_texture().get_image().save_png(abs_dir.path_join("06_visual_settings_panel_open.png"))

	print("ArenaMainController: Visual atmosphere capture complete in ", abs_dir)
	get_tree().quit(0)


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await RenderingServer.frame_post_draw


func _setup_soft_cel_courtyard() -> void:
	var courtyard := SoftCelCourtyard.new()
	courtyard.name = "SoftCelCourtyard"
	var legacy: Array[Node3D] = [showcase_props, get_node("Fireflies") as Node3D]
	courtyard.setup(_profile, legacy)
	add_child(courtyard)
