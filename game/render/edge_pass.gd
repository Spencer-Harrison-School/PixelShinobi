@tool
class_name EdgePass
extends MeshInstance3D
## Screen-space 1px illustrative edge post-process inside the internal pixel SubViewport.
## Uses negative render_priority (-100) and discards non-edge pixels so transparent contact
## shadows and spell VFX render cleanly on top.

const EDGE_PASS_SHADER_PATH := "res://render/edge_pass.gdshader"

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

@export var key_light: DirectionalLight3D

@export_group("Thresholds")
@export_range(0.05, 3.0, 0.01) var depth_threshold: float = 0.42:
	set(value):
		depth_threshold = clampf(value, 0.05, 3.0)
		_sync_shader_params()

@export_range(0.0, 2.0, 0.01) var grazing_depth_bias: float = 0.28:
	set(value):
		grazing_depth_bias = clampf(value, 0.0, 2.0)
		_sync_shader_params()

@export_range(0.05, 1.2, 0.01) var normal_threshold: float = 0.32:
	set(value):
		normal_threshold = clampf(value, 0.05, 1.2)
		_sync_shader_params()

@export_range(0.0, 0.15, 0.005) var convexity_bias: float = 0.015:
	set(value):
		convexity_bias = clampf(value, 0.0, 0.15)
		_sync_shader_params()

@export_group("Debug")
@export var debug_visualize_classes: bool = false:
	set(value):
		debug_visualize_classes = value
		_sync_shader_params()

var _edge_material: ShaderMaterial


func _ready() -> void:
	_ensure_quad_and_material()
	if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.connect(_on_style_profile_changed)
	apply_profile()


func _exit_tree() -> void:
	if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.disconnect(_on_style_profile_changed)


func _process(_delta: float) -> void:
	_sync_key_light_direction()


func apply_profile() -> void:
	_ensure_quad_and_material()
	_sync_shader_params()
	_sync_key_light_direction()


func _ensure_quad_and_material() -> void:
	if mesh == null or not (mesh is QuadMesh):
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		quad.flip_faces = true
		mesh = quad

	extra_cull_margin = 16384.0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED

	if _edge_material == null:
		if material_override is ShaderMaterial:
			_edge_material = material_override as ShaderMaterial
		else:
			_edge_material = ShaderMaterial.new()
			material_override = _edge_material
	if _edge_material.shader == null and ResourceLoader.exists(EDGE_PASS_SHADER_PATH):
		_edge_material.shader = load(EDGE_PASS_SHADER_PATH) as Shader
	# Render before priority-0 transparents (contact shadows, spell VFX) so edges never erase them.
	_edge_material.render_priority = -100


func _sync_shader_params() -> void:
	if _edge_material == null:
		return
	var enabled: bool = style_profile.edges_enabled if style_profile != null else true
	var hi_str: float = style_profile.edge_highlight_strength if style_profile != null else 0.45
	var sil_str: float = style_profile.edge_silhouette_strength if style_profile != null else 0.52
	var con_str: float = style_profile.edge_concave_strength if style_profile != null else 0.36
	var dark_str: float = style_profile.edge_convex_dark_strength if style_profile != null else 0.22
	var hue_shift_on: bool = style_profile.hue_shift_enabled if style_profile != null else true
	var sh_tint: Color = style_profile.edge_shadow_tint if style_profile != null else Color(0.36, 0.42, 0.62, 1.0)
	var hi_tint: Color = style_profile.edge_highlight_tint if style_profile != null else Color(1.18, 1.12, 0.96, 1.0)
	var min_col: Color = style_profile.edge_min_outline_color if style_profile != null else Color(0.08, 0.09, 0.16, 1.0)
	if not hue_shift_on:
		var sh_l: float = sh_tint.get_luminance()
		var hi_l: float = hi_tint.get_luminance()
		var min_l: float = min_col.get_luminance()
		sh_tint = Color(sh_l, sh_l, sh_l, 1.0)
		hi_tint = Color(hi_l, hi_l, hi_l, 1.0)
		min_col = Color(min_l, min_l, min_l, 1.0)

	visible = enabled or debug_visualize_classes
	_edge_material.set_shader_parameter("edges_enabled", enabled)
	_edge_material.set_shader_parameter("debug_visualize_classes", debug_visualize_classes)
	_edge_material.set_shader_parameter("depth_threshold", depth_threshold)
	_edge_material.set_shader_parameter("grazing_depth_bias", grazing_depth_bias)
	_edge_material.set_shader_parameter("normal_threshold", normal_threshold)
	_edge_material.set_shader_parameter("convexity_bias", convexity_bias)
	_edge_material.set_shader_parameter("silhouette_strength", sil_str)
	_edge_material.set_shader_parameter("concave_strength", con_str)
	_edge_material.set_shader_parameter("convex_lit_strength", hi_str)
	_edge_material.set_shader_parameter("convex_dark_strength", dark_str)
	_edge_material.set_shader_parameter("edge_shadow_tint", sh_tint)
	_edge_material.set_shader_parameter("edge_highlight_tint", hi_tint)
	_edge_material.set_shader_parameter("min_outline_color", min_col)


func _sync_key_light_direction() -> void:
	if _edge_material == null or key_light == null or not key_light.is_inside_tree():
		return
	# DirectionalLight3D emits along local -Z. The shader needs the direction toward it.
	var to_light: Vector3 = key_light.global_basis.z.normalized()
	_edge_material.set_shader_parameter("key_light_world_dir", to_light)
	_edge_material.set_shader_parameter("key_light_active", key_light.is_visible_in_tree() and key_light.light_energy > 0.0)


func _on_style_profile_changed() -> void:
	if is_inside_tree():
		apply_profile()
