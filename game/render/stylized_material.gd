@tool
class_name StylizedMaterial
extends ShaderMaterial
## Stylized 3D pixel-art material backed by lighting_ramp.gdshader (or its double-sided variant).
## Profile overrides stay in private runtime fields so apply_profile() never mutates exported
## properties or clobbers per-material opt-outs on shared .tres resources.

const LIGHTING_RAMP_SHADER_PATH := "res://render/lighting_ramp.gdshader"
const LIGHTING_RAMP_DOUBLE_SIDED_SHADER_PATH := "res://render/lighting_ramp_double_sided.gdshader"
const DEFAULT_RAMP_PATH := "res://render/ramps/ramp_default_warm_cool.tres"

@export_group("Base")
@export var base_color: Color = Color(1.0, 1.0, 1.0, 1.0):
	set(value):
		base_color = value
		_ensure_shader()
		set_shader_parameter("base_color", base_color)

@export var albedo_texture: Texture2D:
	set(value):
		albedo_texture = value
		_ensure_shader()
		set_shader_parameter("use_albedo_texture", albedo_texture != null)
		if albedo_texture != null:
			set_shader_parameter("albedo_texture", albedo_texture)

@export var double_sided: bool = false:
	set(value):
		if double_sided == value:
			return
		double_sided = value
		_apply_shader_variant()

@export_group("Lighting Ramp")
@export var ramp_texture: Texture2D:
	set(value):
		ramp_texture = value
		_ensure_shader()
		if ramp_texture != null:
			set_shader_parameter("ramp_texture", ramp_texture)

@export var band_thresholds: Vector4 = Vector4(0.15, 0.35, 0.60, 0.85):
	set(value):
		var t0: float = clampf(value.x, 0.0, 1.0)
		var t1: float = clampf(maxf(t0, value.y), 0.0, 1.0)
		var t2: float = clampf(maxf(t1, value.z), 0.0, 1.0)
		var t3: float = clampf(maxf(t2, value.w), 0.0, 1.0)
		band_thresholds = Vector4(t0, t1, t2, t3)
		_ensure_shader()
		set_shader_parameter("band_thresholds", band_thresholds)

@export_range(1, 8, 1) var direct_light_bands: int = 4:
	set(value):
		direct_light_bands = clampi(value, 1, 8)
		_sync_effective_lighting_overrides()

@export var shadow_tint: Color = Color(0.64, 0.74, 0.94, 1.0):
	set(value):
		shadow_tint = value
		_ensure_shader()
		set_shader_parameter("shadow_tint", shadow_tint)

@export_range(0.0, 1.0, 0.01) var shadow_tint_strength: float = 0.55:
	set(value):
		shadow_tint_strength = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("shadow_tint_strength", shadow_tint_strength)

@export var highlight_tint: Color = Color(1.08, 0.99, 0.86, 1.0):
	set(value):
		highlight_tint = value
		_ensure_shader()
		set_shader_parameter("highlight_tint", highlight_tint)

@export_range(0.0, 1.0, 0.01) var highlight_tint_strength: float = 0.45:
	set(value):
		highlight_tint_strength = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("highlight_tint_strength", highlight_tint_strength)

@export_range(0.0, 1.0, 0.01) var shadow_floor_strength: float = 0.32:
	set(value):
		shadow_floor_strength = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("shadow_floor_strength", shadow_floor_strength)

@export_group("Shadow Penumbra")
@export var quantize_shadow_penumbra: bool = true:
	set(value):
		quantize_shadow_penumbra = value
		_sync_effective_lighting_overrides()

@export_range(1, 4, 1) var shadow_penumbra_bands: int = 3:
	set(value):
		shadow_penumbra_bands = clampi(value, 1, 4)
		_sync_effective_lighting_overrides()

@export_group("Surface & Phase 4 Hooks")
@export_range(0.0, 1.0, 0.01) var roughness: float = 0.80:
	set(value):
		roughness = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("roughness_value", roughness)

@export_range(0.0, 1.0, 0.01) var metallic: float = 0.0:
	set(value):
		metallic = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("metallic_value", metallic)

@export_range(1, 4, 1) var specular_band_count: int = 2:
	set(value):
		specular_band_count = clampi(value, 1, 4)
		_ensure_shader()
		set_shader_parameter("specular_band_count", specular_band_count)

@export_range(0.0, 2.0, 0.01) var specular_intensity: float = 0.0:
	set(value):
		specular_intensity = clampf(value, 0.0, 2.0)
		_ensure_shader()
		set_shader_parameter("specular_intensity", specular_intensity)

## Values <= 0.001 opt out of EdgePass via the Forward+ normal-roughness sentinel.
@export_range(0.0, 1.0, 0.01) var edge_strength: float = 1.0:
	set(value):
		edge_strength = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("edge_strength", edge_strength)

@export_group("Wet Surface Reflections")
@export_range(0.0, 1.0, 0.01) var wetness_amount: float = 0.0:
	set(value):
		wetness_amount = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("wetness_amount", wetness_amount)

@export_range(0.02, 2.0, 0.01) var wetness_puddle_scale: float = 0.24:
	set(value):
		wetness_puddle_scale = clampf(value, 0.02, 2.0)
		_ensure_shader()
		set_shader_parameter("wetness_puddle_scale", wetness_puddle_scale)

@export_range(0.06, 0.45, 0.005) var wetness_roughness: float = 0.075:
	set(value):
		wetness_roughness = clampf(value, 0.06, 0.45)
		_ensure_shader()
		set_shader_parameter("wetness_roughness", wetness_roughness)

@export_range(0.0, 0.65, 0.01) var wetness_darken: float = 0.36:
	set(value):
		wetness_darken = clampf(value, 0.0, 0.65)
		_ensure_shader()
		set_shader_parameter("wetness_darken", wetness_darken)

@export_range(0.0, 1.5, 0.05) var wetness_specular_boost: float = 0.65:
	set(value):
		wetness_specular_boost = clampf(value, 0.0, 1.5)
		_ensure_shader()
		set_shader_parameter("wetness_specular_boost", wetness_specular_boost)

@export_group("Rim")
@export_range(0.0, 1.0, 0.01) var rim_strength: float = 0.0:
	set(value):
		rim_strength = clampf(value, 0.0, 1.0)
		_ensure_shader()
		set_shader_parameter("rim_strength", rim_strength)

@export_range(1.0, 8.0, 0.1) var rim_power: float = 3.8:
	set(value):
		rim_power = clampf(value, 1.0, 8.0)
		_ensure_shader()
		set_shader_parameter("rim_power", rim_power)

@export_range(0.05, 0.95, 0.01) var rim_threshold: float = 0.42:
	set(value):
		rim_threshold = clampf(value, 0.05, 0.95)
		_ensure_shader()
		set_shader_parameter("rim_threshold", rim_threshold)

@export_group("Emission")
@export var emission_color: Color = Color(0.0, 0.0, 0.0, 1.0):
	set(value):
		emission_color = value
		_ensure_shader()
		set_shader_parameter("emission_color", emission_color)

@export_range(0.0, 16.0, 0.05) var emission_intensity: float = 0.0:
	set(value):
		emission_intensity = maxf(0.0, value)
		_ensure_shader()
		set_shader_parameter("emission_intensity", emission_intensity)

var _has_profile_override: bool = false
var _profile_direct_light_bands: int = 4
var _profile_local_light_falloff_bands: int = 0
var _profile_quantize_penumbra: bool = true
var _profile_penumbra_bands: int = 3
var _profile_hue_shift_enabled: bool = true
var _profile_quantized_lighting_enabled: bool = true
var _profile_wet_surfaces_enabled: bool = true
var _profile_emissions_enabled: bool = true
var _rim_enabled: bool = true
var _profile_rim_strength: float = 0.15
var _specular_enabled: bool = true
var _texel_snapping_enabled: bool = false
var _texel_snap_density: float = 16.0
var _light_band_softness: float = 0.0


func _init() -> void:
	_ensure_shader()
	_sync_all_shader_params()


func apply_profile(profile: VisualStyleProfile) -> void:
	if profile == null:
		return
	_has_profile_override = true
	_profile_direct_light_bands = profile.direct_light_bands
	_profile_local_light_falloff_bands = profile.local_light_falloff_bands
	_profile_quantize_penumbra = profile.quantize_shadow_penumbra
	_profile_penumbra_bands = profile.shadow_penumbra_bands
	_profile_hue_shift_enabled = profile.hue_shift_enabled
	_profile_quantized_lighting_enabled = profile.quantized_lighting_enabled
	_profile_wet_surfaces_enabled = profile.wet_surfaces_enabled
	_profile_emissions_enabled = profile.emissions_enabled
	_rim_enabled = profile.rim_enabled
	_profile_rim_strength = profile.rim_strength
	_specular_enabled = profile.specular_enabled
	_texel_snapping_enabled = profile.texel_snapping_enabled
	_texel_snap_density = profile.texel_snap_density
	_light_band_softness = profile.light_band_softness
	set_shader_parameter("surface_texture_strength", profile.surface_texture_strength)
	set_shader_parameter("ink_hatching_enabled", profile.ink_print_enabled)
	_sync_effective_lighting_overrides()


func _apply_shader_variant() -> void:
	var target_path: String = LIGHTING_RAMP_DOUBLE_SIDED_SHADER_PATH if double_sided else LIGHTING_RAMP_SHADER_PATH
	if ResourceLoader.exists(target_path):
		shader = load(target_path) as Shader
	_sync_all_shader_params()


func _ensure_shader() -> void:
	if shader == null:
		var target_path: String = LIGHTING_RAMP_DOUBLE_SIDED_SHADER_PATH if double_sided else LIGHTING_RAMP_SHADER_PATH
		if ResourceLoader.exists(target_path):
			shader = load(target_path) as Shader
	if ramp_texture == null and ResourceLoader.exists(DEFAULT_RAMP_PATH):
		ramp_texture = load(DEFAULT_RAMP_PATH) as Texture2D


func _sync_effective_lighting_overrides() -> void:
	_ensure_shader()
	var eff_bands: int = _profile_direct_light_bands if _has_profile_override else direct_light_bands
	var eff_quantize: bool = quantize_shadow_penumbra and (_profile_quantize_penumbra if _has_profile_override else true)
	var eff_penumbra_bands: int = _profile_penumbra_bands if _has_profile_override else shadow_penumbra_bands
	set_shader_parameter("hue_shift_enabled", _profile_hue_shift_enabled)
	set_shader_parameter("quantized_lighting_enabled", _profile_quantized_lighting_enabled)
	set_shader_parameter("wet_surfaces_enabled", _profile_wet_surfaces_enabled)
	set_shader_parameter("emissions_enabled", _profile_emissions_enabled)
	set_shader_parameter("direct_light_bands", eff_bands)
	set_shader_parameter("light_band_softness", _light_band_softness)
	set_shader_parameter("local_light_falloff_bands", _profile_local_light_falloff_bands)
	set_shader_parameter("quantize_shadow_penumbra", eff_quantize)
	set_shader_parameter("shadow_penumbra_bands", eff_penumbra_bands)
	set_shader_parameter("rim_enabled", _rim_enabled)
	set_shader_parameter("profile_rim_strength", _profile_rim_strength)
	set_shader_parameter("specular_enabled", _specular_enabled)
	set_shader_parameter("texel_snapping_enabled", _texel_snapping_enabled)
	set_shader_parameter("texel_snap_density", _texel_snap_density)


func _sync_all_shader_params() -> void:
	_ensure_shader()
	set_shader_parameter("base_color", base_color)
	set_shader_parameter("use_albedo_texture", albedo_texture != null)
	if albedo_texture != null:
		set_shader_parameter("albedo_texture", albedo_texture)
	if ramp_texture != null:
		set_shader_parameter("ramp_texture", ramp_texture)
	set_shader_parameter("band_thresholds", band_thresholds)
	set_shader_parameter("shadow_tint", shadow_tint)
	set_shader_parameter("shadow_tint_strength", shadow_tint_strength)
	set_shader_parameter("highlight_tint", highlight_tint)
	set_shader_parameter("highlight_tint_strength", highlight_tint_strength)
	set_shader_parameter("shadow_floor_strength", shadow_floor_strength)
	set_shader_parameter("roughness_value", roughness)
	set_shader_parameter("metallic_value", metallic)
	set_shader_parameter("specular_band_count", specular_band_count)
	set_shader_parameter("specular_intensity", specular_intensity)
	set_shader_parameter("edge_strength", edge_strength)
	set_shader_parameter("wetness_amount", wetness_amount)
	set_shader_parameter("wetness_puddle_scale", wetness_puddle_scale)
	set_shader_parameter("wetness_roughness", wetness_roughness)
	set_shader_parameter("wetness_darken", wetness_darken)
	set_shader_parameter("wetness_specular_boost", wetness_specular_boost)
	set_shader_parameter("rim_strength", rim_strength)
	set_shader_parameter("rim_power", rim_power)
	set_shader_parameter("rim_threshold", rim_threshold)
	set_shader_parameter("emission_color", emission_color)
	set_shader_parameter("emission_intensity", emission_intensity)
	_sync_effective_lighting_overrides()
