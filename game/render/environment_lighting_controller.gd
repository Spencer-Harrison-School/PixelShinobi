@tool
class_name EnvironmentLightingController
extends Node
## Configures the warm key DirectionalLight3D, smooth hemispherical ambient sky,
## linear HDR tone mapping, and runtime VisualStyleProfile propagation to StylizedMaterials.

const HEMI_SKY_SHADER_PATH := "res://render/hemispherical_sky.gdshader"

signal lighting_updated

@export var style_profile: VisualStyleProfile:
	set(value):
		if style_profile == value:
			return
		if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
			style_profile.changed.disconnect(_on_style_profile_changed)
		style_profile = value
		if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
			style_profile.changed.connect(_on_style_profile_changed)
		if is_inside_tree():
			apply_profile()

@export_group("Scene References")
@export var world_environment: WorldEnvironment
@export var key_light: DirectionalLight3D
@export var material_root: Node

@export_group("Key Light Direction & Shadows")
@export_range(-180.0, 180.0, 1.0, "suffix:deg") var key_light_yaw_degrees: float = -35.0:
	set(value):
		key_light_yaw_degrees = value
		if is_inside_tree():
			_apply_key_light()

@export_range(10.0, 85.0, 1.0, "suffix:deg") var key_light_pitch_degrees: float = 48.0:
	set(value):
		key_light_pitch_degrees = clampf(value, 10.0, 85.0)
		if is_inside_tree():
			_apply_key_light()

@export_range(10.0, 120.0, 1.0) var shadow_max_distance: float = 45.0:
	set(value):
		shadow_max_distance = maxf(10.0, value)
		if is_inside_tree():
			_apply_key_light()

@export_range(0.0, 0.2, 0.005) var shadow_bias: float = 0.03:
	set(value):
		shadow_bias = clampf(value, 0.0, 0.2)
		if is_inside_tree():
			_apply_key_light()

@export_range(0.0, 3.0, 0.05) var shadow_normal_bias: float = 1.0:
	set(value):
		shadow_normal_bias = clampf(value, 0.0, 3.0)
		if is_inside_tree():
			_apply_key_light()

@export_range(0.0, 4.0, 0.05) var shadow_blur: float = 1.35:
	set(value):
		shadow_blur = clampf(value, 0.0, 4.0)
		if is_inside_tree():
			_apply_key_light()

@export_group("Backdrop")
@export var background_color: Color = Color(0.11, 0.13, 0.19, 1.0):
	set(value):
		background_color = value
		if is_inside_tree():
			_apply_environment()

@export var ground_bounce_color: Color = Color(0.46, 0.38, 0.31, 1.0):
	set(value):
		ground_bounce_color = value
		if is_inside_tree():
			_apply_environment()

var _hemi_sky_material: ShaderMaterial


func _ready() -> void:
	if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.connect(_on_style_profile_changed)
	apply_profile()


func set_key_light_direction(yaw_deg: float, pitch_deg: float) -> void:
	key_light_yaw_degrees = yaw_deg
	key_light_pitch_degrees = clampf(pitch_deg, 10.0, 85.0)
	_apply_key_light()
	lighting_updated.emit()


func apply_profile() -> void:
	_apply_key_light()
	_apply_environment()
	sync_stylized_materials()
	lighting_updated.emit()


func sync_stylized_materials(root_override: Node = null) -> void:
	if style_profile == null:
		return
	var root: Node = root_override if root_override != null else material_root
	if root == null:
		root = get_parent()
	if root == null:
		return
	var visited: Dictionary = {}
	_sync_recursive(root, visited)


func _sync_recursive(node: Node, visited: Dictionary) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		_apply_profile_to_material(mi.material_override, visited)
		var mesh: Mesh = mi.mesh
		if mesh != null:
			var surf_count: int = mesh.get_surface_count()
			for i: int in range(surf_count):
				_apply_profile_to_material(mi.get_surface_override_material(i), visited)
				_apply_profile_to_material(mesh.surface_get_material(i), visited)
	for child: Node in node.get_children():
		_sync_recursive(child, visited)


func _apply_profile_to_material(mat: Material, visited: Dictionary) -> void:
	if mat == null or not (mat is StylizedMaterial):
		return
	var id: int = mat.get_instance_id()
	if visited.has(id):
		return
	visited[id] = true
	(mat as StylizedMaterial).apply_profile(style_profile)


func _apply_key_light() -> void:
	if key_light == null:
		return
	var color: Color = style_profile.key_light_color if style_profile != null else Color(1.0, 0.92, 0.78, 1.0)
	var energy: float = style_profile.key_light_energy if style_profile != null else 1.55

	key_light.light_color = color
	key_light.light_energy = energy
	key_light.shadow_enabled = true
	key_light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key_light.directional_shadow_max_distance = shadow_max_distance
	key_light.shadow_bias = shadow_bias
	key_light.shadow_normal_bias = shadow_normal_bias
	key_light.shadow_blur = shadow_blur

	var yaw_rad: float = deg_to_rad(key_light_yaw_degrees)
	var pitch_rad: float = deg_to_rad(-key_light_pitch_degrees)
	var light_basis: Basis = Basis.from_euler(Vector3(pitch_rad, yaw_rad, 0.0), EULER_ORDER_YXZ)
	key_light.global_basis = light_basis


func _apply_environment() -> void:
	if world_environment == null:
		return
	var env: Environment = world_environment.environment
	if env == null:
		env = Environment.new()
		world_environment.environment = env

	var sky_col: Color = style_profile.ambient_sky_color if style_profile != null else Color(0.42, 0.56, 0.84, 1.0)
	var ground_col: Color = style_profile.ambient_ground_color if style_profile != null else Color(0.32, 0.27, 0.25, 1.0)
	var ambient_energy: float = style_profile.ambient_strength if style_profile != null else 0.30
	var bounce_str: float = style_profile.ground_bounce_strength if style_profile != null else 0.22

	if _hemi_sky_material == null:
		_hemi_sky_material = ShaderMaterial.new()
		if ResourceLoader.exists(HEMI_SKY_SHADER_PATH):
			_hemi_sky_material.shader = load(HEMI_SKY_SHADER_PATH) as Shader

	_hemi_sky_material.set_shader_parameter("sky_color", sky_col)
	_hemi_sky_material.set_shader_parameter("ground_color", ground_col)
	_hemi_sky_material.set_shader_parameter("ground_bounce_color", ground_bounce_color)
	_hemi_sky_material.set_shader_parameter("ground_bounce_strength", bounce_str)

	var sky: Sky = env.sky
	if sky == null:
		sky = Sky.new()
		env.sky = sky
	sky.sky_material = _hemi_sky_material
	sky.process_mode = Sky.PROCESS_MODE_QUALITY

	# Flat atmospheric backdrop color while using the hemispherical sky for smooth indirect ambient.
	env.background_mode = Environment.BG_COLOR
	env.background_color = background_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = ambient_energy
	# Linear HDR tone mapping once at the end, fixed exposure (no fast auto-exposure).
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0


func _on_style_profile_changed() -> void:
	if is_inside_tree():
		apply_profile()
