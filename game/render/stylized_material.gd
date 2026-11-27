@tool
class_name StylizedMaterial
extends ShaderMaterial
## Stylized 3D pixel-art material backed by lighting_ramp.gdshader.
## Exposes all spec parameters (base color, swappable ramp, band thresholds, cool/warm tints,
## roughness, metallic, specular/edge/rim parameters, emission) for runtime tuning.

const LIGHTING_RAMP_SHADER_PATH := "res://render/lighting_ramp.gdshader"
const DEFAULT_RAMP_PATH := "res://render/ramps/ramp_default_warm_cool.tres"

@export_group("Base")
@export var base_color: Color = Color(1.0, 1.0, 1.0, 1.0):
	set(value):
		base_color = value
		_sync_shader_params()

@export var albedo_texture: Texture2D:
	set(value):
		albedo_texture = value
		_sync_shader_params()

@export_group("Lighting Ramp")
@export var ramp_texture: Texture2D:
	set(value):
		ramp_texture = value
		_sync_shader_params()

@export var band_thresholds: Vector4 = Vector4(0.15, 0.35, 0.60, 0.85):
	set(value):
		var t0: float = clampf(value.x, 0.0, 1.0)
		var t1: float = clampf(maxf(t0, value.y), 0.0, 1.0)
		var t2: float = clampf(maxf(t1, value.z), 0.0, 1.0)
		var t3: float = clampf(maxf(t2, value.w), 0.0, 1.0)
		band_thresholds = Vector4(t0, t1, t2, t3)
		_sync_shader_params()

@export_range(1, 8, 1) var direct_light_bands: int = 4:
	set(value):
		direct_light_bands = clampi(value, 1, 8)
		_sync_shader_params()

@export var shadow_tint: Color = Color(0.64, 0.74, 0.94, 1.0):
	set(value):
		shadow_tint = value
		_sync_shader_params()

@export_range(0.0, 1.0, 0.01) var shadow_tint_strength: float = 0.55:
	set(value):
		shadow_tint_strength = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export var highlight_tint: Color = Color(1.08, 0.99, 0.86, 1.0):
	set(value):
		highlight_tint = value
		_sync_shader_params()

@export_range(0.0, 1.0, 0.01) var highlight_tint_strength: float = 0.45:
	set(value):
		highlight_tint_strength = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export_range(0.0, 1.0, 0.01) var shadow_floor_strength: float = 0.32:
	set(value):
		shadow_floor_strength = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export_group("Shadow Penumbra")
@export var quantize_shadow_penumbra: bool = true:
	set(value):
		quantize_shadow_penumbra = value
		_sync_shader_params()

@export_range(1, 4, 1) var shadow_penumbra_bands: int = 3:
	set(value):
		shadow_penumbra_bands = clampi(value, 1, 4)
		_sync_shader_params()

@export_group("Surface & Phase 4 Hooks")
@export_range(0.0, 1.0, 0.01) var roughness: float = 0.80:
	set(value):
		roughness = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export_range(0.0, 1.0, 0.01) var metallic: float = 0.0:
	set(value):
		metallic = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export_range(1, 4, 1) var specular_band_count: int = 2:
	set(value):
		specular_band_count = clampi(value, 1, 4)
		_sync_shader_params()

@export_range(0.0, 2.0, 0.01) var specular_intensity: float = 0.0:
	set(value):
		specular_intensity = clampf(value, 0.0, 2.0)
		_sync_shader_params()

@export_range(0.0, 1.0, 0.01) var edge_strength: float = 1.0:
	set(value):
		edge_strength = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export_range(0.0, 1.0, 0.01) var rim_strength: float = 0.0:
	set(value):
		rim_strength = clampf(value, 0.0, 1.0)
		_sync_shader_params()

@export_range(1.0, 8.0, 0.1) var rim_power: float = 3.8:
	set(value):
		rim_power = clampf(value, 1.0, 8.0)
		_sync_shader_params()

@export_range(0.05, 0.95, 0.01) var rim_threshold: float = 0.42:
	set(value):
		rim_threshold = clampf(value, 0.05, 0.95)
		_sync_shader_params()

var _rim_enabled: bool = true
var _profile_rim_strength: float = 0.15
var _specular_enabled: bool = true

@export_group("Emission")
@export var emission_color: Color = Color(0.0, 0.0, 0.0, 1.0):
	set(value):
		emission_color = value
		_sync_shader_params()

@export_range(0.0, 16.0, 0.05) var emission_intensity: float = 0.0:
	set(value):
		emission_intensity = maxf(0.0, value)
		_sync_shader_params()


func _init() -> void:
	_ensure_shader()
	_sync_shader_params()


func apply_profile(profile: VisualStyleProfile) -> void:
	if profile == null:
		return
	direct_light_bands = profile.direct_light_bands
	quantize_shadow_penumbra = profile.quantize_shadow_penumbra
	shadow_penumbra_bands = profile.shadow_penumbra_bands
	_rim_enabled = profile.rim_enabled
	_profile_rim_strength = profile.rim_strength
	_specular_enabled = profile.specular_enabled
	_sync_shader_params()


func _ensure_shader() -> void:
	if shader == null and ResourceLoader.exists(LIGHTING_RAMP_SHADER_PATH):
		shader = load(LIGHTING_RAMP_SHADER_PATH) as Shader
	if ramp_texture == null and ResourceLoader.exists(DEFAULT_RAMP_PATH):
		ramp_texture = load(DEFAULT_RAMP_PATH) as Texture2D


func _sync_shader_params() -> void:
	_ensure_shader()
	set_shader_parameter("base_color", base_color)
	set_shader_parameter("use_albedo_texture", albedo_texture != null)
	if albedo_texture != null:
		set_shader_parameter("albedo_texture", albedo_texture)
	if ramp_texture != null:
		set_shader_parameter("ramp_texture", ramp_texture)
	set_shader_parameter("band_thresholds", band_thresholds)
	set_shader_parameter("direct_light_bands", direct_light_bands)
	set_shader_parameter("shadow_tint", shadow_tint)
	set_shader_parameter("shadow_tint_strength", shadow_tint_strength)
	set_shader_parameter("highlight_tint", highlight_tint)
	set_shader_parameter("highlight_tint_strength", highlight_tint_strength)
	set_shader_parameter("shadow_floor_strength", shadow_floor_strength)
	set_shader_parameter("quantize_shadow_penumbra", quantize_shadow_penumbra)
	set_shader_parameter("shadow_penumbra_bands", shadow_penumbra_bands)
	set_shader_parameter("roughness_value", roughness)
	set_shader_parameter("metallic_value", metallic)
	set_shader_parameter("specular_enabled", _specular_enabled)
	set_shader_parameter("specular_band_count", specular_band_count)
	set_shader_parameter("specular_intensity", specular_intensity)
	set_shader_parameter("edge_strength", edge_strength)
	set_shader_parameter("rim_enabled", _rim_enabled)
	set_shader_parameter("rim_strength", rim_strength)
	set_shader_parameter("profile_rim_strength", _profile_rim_strength)
	set_shader_parameter("rim_power", rim_power)
	set_shader_parameter("rim_threshold", rim_threshold)
	set_shader_parameter("emission_color", emission_color)
	set_shader_parameter("emission_intensity", emission_intensity)
