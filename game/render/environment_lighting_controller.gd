@tool
class_name EnvironmentLightingController
extends Node
## Configures the key DirectionalLight3D, smooth hemispherical ambient sky, hue-shifted illumination,
## SSAO, contact shadows, dynamic indirect light (SDFGI/VoxelGI + SSIL), baked probes/bounce,
## dynamic 3D shadows, SSR, atmospheric & volumetric fog (+ magical mist FogVolumes),
## screen-space distortion, stylized water, emissions, restrained selective HDR bloom,
## and runtime VisualStyleProfile propagation.

const HEMI_SKY_SHADER_PATH := "res://render/hemispherical_sky.gdshader"
const CONTACT_SHADOW_SHADER_PATH := "res://render/contact_shadow.gdshader"
const META_ORIGINAL_SHADOW := "_t026_original_shadow_enabled"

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
@export var voxel_gi: VoxelGI
@export var contact_shadows_root: Node
@export var local_lights_root: Node
@export var firefly_field: PixelFireflies
@export var baked_lighting_root: Node
@export var volumetric_mist_root: Node
@export var distortion_root: Node
@export var water_root: Node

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
@export var background_color: Color = Color(0.07, 0.09, 0.15, 1.0):
	set(value):
		background_color = value
		if is_inside_tree():
			_apply_environment()

@export var ground_bounce_color: Color = Color(0.46, 0.36, 0.28, 1.0):
	set(value):
		ground_bounce_color = value
		if is_inside_tree():
			_apply_environment()

var _hemi_sky_material: ShaderMaterial
var _suppress_light_apply: bool = false


## Bind the shared lighting pipeline to labs that construct their 3D stage in code.
static func attach_to_stage(
	world: Node3D,
	environment: WorldEnvironment,
	sun: DirectionalLight3D,
	profile: VisualStyleProfile,
	fireflies: PixelFireflies
) -> void:
	var lighting := EnvironmentLightingController.new()
	lighting.style_profile = profile
	lighting.world_environment = environment
	lighting.key_light = sun
	lighting.material_root = world
	lighting.firefly_field = fireflies
	lighting.key_light_yaw_degrees = sun.rotation_degrees.y
	lighting.key_light_pitch_degrees = -sun.rotation_degrees.x
	world.add_child(lighting)
	var edges := EdgePass.new()
	edges.style_profile = profile
	edges.key_light = sun
	edges.convexity_bias = minf(edges.convexity_bias, 0.3 * profile.ortho_size / float(profile.internal_resolution.y))
	world.add_child(edges)


func _ready() -> void:
	if style_profile != null and not style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.connect(_on_style_profile_changed)
	apply_profile()


func _exit_tree() -> void:
	if style_profile != null and style_profile.changed.is_connected(_on_style_profile_changed):
		style_profile.changed.disconnect(_on_style_profile_changed)


func set_key_light_direction(yaw_deg: float, pitch_deg: float) -> void:
	_suppress_light_apply = true
	key_light_yaw_degrees = yaw_deg
	key_light_pitch_degrees = clampf(pitch_deg, 10.0, 85.0)
	_suppress_light_apply = false
	_apply_key_light()
	lighting_updated.emit()


func apply_profile() -> void:
	_apply_key_light()
	_apply_environment()
	_apply_contact_shadows()
	_apply_scene_feature_roots()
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
	# Rigged enemies own their material slots through the same renderer as the player.
	if node is SparringPartner:
		(node as SparringPartner).apply_style_profile(style_profile)
	if node is ShinobiNatureRenderer:
		(node as ShinobiNatureRenderer).style_profile = style_profile
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		_apply_profile_to_material(mi.material_override, visited)
		var mesh: Mesh = mi.mesh
		if mesh != null:
			var surf_count: int = mesh.get_surface_count()
			for i: int in range(surf_count):
				_apply_profile_to_material(mi.get_surface_override_material(i), visited)
				_apply_profile_to_material(mesh.surface_get_material(i), visited)
	elif node is MultiMeshInstance3D:
		var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
		_apply_profile_to_material(mmi.material_override, visited)
		if mmi.multimesh != null and mmi.multimesh.mesh != null:
			var mm_mesh: Mesh = mmi.multimesh.mesh
			for i: int in range(mm_mesh.get_surface_count()):
				_apply_profile_to_material(mm_mesh.surface_get_material(i), visited)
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
	if _suppress_light_apply or key_light == null:
		return
	var hue_shift_on: bool = style_profile.hue_shift_enabled if style_profile != null else true
	var color: Color = style_profile.key_light_color if style_profile != null else Color(1.0, 0.92, 0.78, 1.0)
	if not hue_shift_on:
		var luma: float = color.get_luminance()
		color = Color(luma, luma, luma, 1.0)
	var energy: float = style_profile.key_light_energy if style_profile != null else 1.55
	var shadows_on: bool = style_profile.dynamic_shadows_enabled if style_profile != null else true

	key_light.light_color = color
	key_light.light_energy = energy
	key_light.shadow_enabled = shadows_on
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

	var hue_shift_on: bool = style_profile.hue_shift_enabled if style_profile != null else true
	var sky_col: Color = style_profile.ambient_sky_color if style_profile != null else Color(0.42, 0.56, 0.84, 1.0)
	var ground_col: Color = style_profile.ambient_ground_color if style_profile != null else Color(0.32, 0.27, 0.25, 1.0)
	var bounce_col: Color = ground_bounce_color
	if not hue_shift_on:
		var sky_l: float = sky_col.get_luminance()
		var grd_l: float = ground_col.get_luminance()
		var bnc_l: float = bounce_col.get_luminance()
		sky_col = Color(sky_l, sky_l, sky_l, 1.0)
		ground_col = Color(grd_l, grd_l, grd_l, 1.0)
		bounce_col = Color(bnc_l, bnc_l, bnc_l, 1.0)

	var ambient_energy: float = style_profile.ambient_strength if style_profile != null else 0.30
	var bounce_str: float = style_profile.ground_bounce_strength if style_profile != null else 0.22

	if _hemi_sky_material == null:
		_hemi_sky_material = ShaderMaterial.new()
		if ResourceLoader.exists(HEMI_SKY_SHADER_PATH):
			_hemi_sky_material.shader = load(HEMI_SKY_SHADER_PATH) as Shader

	_hemi_sky_material.set_shader_parameter("sky_color", sky_col)
	_hemi_sky_material.set_shader_parameter("ground_color", ground_col)
	_hemi_sky_material.set_shader_parameter("ground_bounce_color", bounce_col)
	_hemi_sky_material.set_shader_parameter("ground_bounce_strength", bounce_str)

	var sky: Sky = env.sky
	if sky == null:
		sky = Sky.new()
		env.sky = sky
	sky.sky_material = _hemi_sky_material
	sky.process_mode = Sky.PROCESS_MODE_QUALITY

	env.background_mode = Environment.BG_SKY if style_profile != null and style_profile.third_person_enabled else Environment.BG_COLOR
	env.background_color = background_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = ambient_energy
	# Linear HDR tone mapping once at the end, fixed exposure (no fast auto-exposure).
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.tonemap_white = 6.0

	_apply_ao(env)
	_apply_indirect_light(env)
	_apply_ssr(env)
	_apply_fog(env)
	_apply_volumetric_fog(env)
	_apply_bloom(env)


func _apply_ao(env: Environment) -> void:
	var ao_on: bool = style_profile.ao_enabled if style_profile != null else false
	var ao_str: float = style_profile.ao_strength if style_profile != null else 0.34
	var ao_rad: float = style_profile.ao_radius if style_profile != null else 1.05
	var ao_light: float = style_profile.ao_light_affect if style_profile != null else 0.28

	env.ssao_enabled = ao_on
	env.ssao_radius = ao_rad
	env.ssao_intensity = ao_str * 2.8
	env.ssao_power = style_profile.ssao_power if style_profile != null else 1.65
	env.ssao_detail = style_profile.ssao_detail if style_profile != null else 0.45
	env.ssao_horizon = style_profile.ssao_horizon if style_profile != null else 0.06
	env.ssao_sharpness = style_profile.ssao_sharpness if style_profile != null else 0.92
	env.ssao_light_affect = ao_light
	env.ssao_ao_channel_affect = 0.0


func _apply_indirect_light(env: Environment) -> void:
	var enabled: bool = style_profile.indirect_light_enabled if style_profile != null else false
	var mode: int = style_profile.indirect_light_mode if style_profile != null else VisualStyleProfile.IndirectLightMode.AMBIENT_ONLY
	var gi_energy: float = style_profile.indirect_light_energy if style_profile != null else 0.95
	var use_ssil: bool = enabled and (style_profile.ssil_enabled if style_profile != null else true)

	env.ssil_enabled = use_ssil
	if use_ssil:
		env.ssil_radius = 4.2
		env.ssil_intensity = gi_energy * 0.68
		env.ssil_sharpness = 0.90
		env.ssil_normal_rejection = 1.0

	if not enabled or mode == VisualStyleProfile.IndirectLightMode.AMBIENT_ONLY:
		env.sdfgi_enabled = false
		if voxel_gi != null:
			voxel_gi.visible = false
		return

	if mode == VisualStyleProfile.IndirectLightMode.VOXEL_GI:
		env.sdfgi_enabled = false
		if voxel_gi != null:
			voxel_gi.visible = true
			if voxel_gi.data != null:
				voxel_gi.data.energy = gi_energy * 0.55
				voxel_gi.data.dynamic_range = 2.0
				voxel_gi.data.bias = 1.5
				voxel_gi.data.normal_bias = 1.0
				voxel_gi.data.propagation = 0.55
				voxel_gi.data.use_two_bounces = false
	elif mode == VisualStyleProfile.IndirectLightMode.SDFGI:
		if voxel_gi != null:
			voxel_gi.visible = false
		env.sdfgi_enabled = true
		env.sdfgi_use_occlusion = true
		env.sdfgi_read_sky_light = true
		env.sdfgi_bounce_feedback = style_profile.sdfgi_bounce_feedback if style_profile != null else 0.50
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = style_profile.sdfgi_min_cell_size if style_profile != null else 0.50
		env.sdfgi_energy = gi_energy * 0.50


func _apply_ssr(env: Environment) -> void:
	var ssr_on: bool = style_profile.ssr_enabled if style_profile != null else false
	var steps: int = style_profile.ssr_max_steps if style_profile != null else 48
	env.ssr_enabled = ssr_on
	env.ssr_max_steps = steps
	env.ssr_fade_in = 0.14
	env.ssr_fade_out = 1.85
	env.ssr_depth_tolerance = 0.25


func _apply_fog(env: Environment) -> void:
	var fog_on: bool = style_profile.fog_enabled if style_profile != null else false
	var fog_str: float = style_profile.fog_strength if style_profile != null else 0.14
	var fog_col: Color = style_profile.fog_color if style_profile != null else Color(0.11, 0.15, 0.25, 1.0)
	env.fog_enabled = fog_on
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = fog_col
	env.fog_light_energy = 0.85
	env.fog_density = fog_str * 0.055
	env.fog_aerial_perspective = 0.18
	env.fog_sky_affect = 0.0
	env.fog_height = 1.0
	env.fog_height_density = fog_str * 0.28


func _apply_volumetric_fog(env: Environment) -> void:
	var vol_on: bool = style_profile.volumetric_fog_enabled if style_profile != null else false
	env.volumetric_fog_enabled = vol_on
	env.volumetric_fog_density = style_profile.volumetric_fog_density if style_profile != null else 0.018
	env.volumetric_fog_albedo = style_profile.volumetric_fog_albedo if style_profile != null else Color(0.28, 0.42, 0.62, 1.0)
	env.volumetric_fog_emission = style_profile.volumetric_fog_emission if style_profile != null else Color(0.03, 0.06, 0.12, 1.0)
	env.volumetric_fog_emission_energy = 0.40
	env.volumetric_fog_gi_inject = 0.65
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 42.0
	env.volumetric_fog_detail_spread = 1.25
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.0


func _apply_bloom(env: Environment) -> void:
	var bloom_on: bool = style_profile.bloom_enabled if style_profile != null else false
	var hybrid_on: bool = style_profile != null and style_profile.hybrid_bloom_enabled
	var bloom_str: float = style_profile.bloom_strength if style_profile != null else 0.18
	var hdr_thresh: float = style_profile.bloom_hdr_threshold if style_profile != null else 1.12
	# When hybrid native-resolution bloom is active, disable the low-res SubViewport glow
	# so the pixel grid stays razor-sharp and bloom renders at full display resolution.
	env.glow_enabled = bloom_on and not hybrid_on
	env.glow_normalized = false
	env.glow_intensity = clampf(bloom_str * 4.2, 0.0, 2.0)
	env.glow_strength = 0.88
	env.glow_bloom = clampf(bloom_str * 1.15, 0.0, 0.42)
	env.glow_hdr_threshold = hdr_thresh
	env.glow_hdr_scale = 1.55
	env.glow_hdr_luminance_cap = 10.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.set_glow_level(0, 0.0)
	env.set_glow_level(1, 0.45)
	env.set_glow_level(2, 0.72)
	env.set_glow_level(3, 0.42)
	env.set_glow_level(4, 0.18)
	env.set_glow_level(5, 0.0)
	env.set_glow_level(6, 0.0)


func _apply_scene_feature_roots() -> void:
	var local_on: bool = style_profile.local_lights_enabled if style_profile != null else true
	var shadows_on: bool = style_profile.dynamic_shadows_enabled if style_profile != null else true
	var baked_on: bool = style_profile.baked_lighting_enabled if style_profile != null else true
	var vol_on: bool = style_profile.volumetric_fog_enabled if style_profile != null else true
	var dist_on: bool = style_profile.screen_space_distortion_enabled if style_profile != null else true
	var water_on: bool = style_profile.water_enabled if style_profile != null else true

	if firefly_field != null:
		firefly_field.local_lighting_enabled = local_on
	if local_lights_root != null:
		if local_lights_root is Node3D:
			(local_lights_root as Node3D).visible = local_on
		_sync_local_light_shadows(local_lights_root, shadows_on)
	if baked_lighting_root != null and baked_lighting_root is Node3D:
		(baked_lighting_root as Node3D).visible = baked_on
	if volumetric_mist_root != null and volumetric_mist_root is Node3D:
		(volumetric_mist_root as Node3D).visible = vol_on
	if distortion_root != null and distortion_root is Node3D:
		(distortion_root as Node3D).visible = dist_on
	if water_root != null and water_root is Node3D:
		(water_root as Node3D).visible = water_on


func _sync_local_light_shadows(node: Node, shadows_on: bool) -> void:
	if node is Light3D:
		var light: Light3D = node as Light3D
		if not light.has_meta(META_ORIGINAL_SHADOW):
			light.set_meta(META_ORIGINAL_SHADOW, light.shadow_enabled)
		var orig: bool = bool(light.get_meta(META_ORIGINAL_SHADOW))
		light.shadow_enabled = orig and shadows_on
	for child: Node in node.get_children():
		_sync_local_light_shadows(child, shadows_on)


func _apply_contact_shadows() -> void:
	if contact_shadows_root == null:
		return
	var enabled: bool = style_profile.contact_shadows_enabled if style_profile != null else true
	var tint: Color = style_profile.ao_tint if style_profile != null else Color(0.22, 0.29, 0.50, 1.0)
	var strength: float = style_profile.contact_shadow_strength if style_profile != null else 0.48
	var bands: int = style_profile.contact_shadow_bands if style_profile != null else 2

	if contact_shadows_root is Node3D and contact_shadows_root != material_root and contact_shadows_root != get_parent():
		(contact_shadows_root as Node3D).visible = enabled

	var visited: Dictionary = {}
	_sync_contact_shadow_materials(contact_shadows_root, enabled, tint, strength, bands, visited)


func _sync_contact_shadow_materials(node: Node, enabled: bool, tint: Color, strength: float, bands: int, visited: Dictionary) -> void:
	var has_contact_mat: bool = false
	if node is GeometryInstance3D:
		var gi: GeometryInstance3D = node as GeometryInstance3D
		if _update_contact_mat(gi.material_override, tint, strength, bands, visited):
			has_contact_mat = true
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null:
			for i: int in range(mi.mesh.get_surface_count()):
				if _update_contact_mat(mi.get_surface_override_material(i), tint, strength, bands, visited):
					has_contact_mat = true
				if _update_contact_mat(mi.mesh.surface_get_material(i), tint, strength, bands, visited):
					has_contact_mat = true
	elif node is MultiMeshInstance3D:
		var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.mesh != null:
			for i: int in range(mmi.multimesh.mesh.get_surface_count()):
				if _update_contact_mat(mmi.multimesh.mesh.surface_get_material(i), tint, strength, bands, visited):
					has_contact_mat = true

	if has_contact_mat and node is Node3D:
		(node as Node3D).visible = enabled

	for child: Node in node.get_children():
		_sync_contact_shadow_materials(child, enabled, tint, strength, bands, visited)


func _update_contact_mat(mat: Material, tint: Color, strength: float, bands: int, visited: Dictionary) -> bool:
	if not (mat is ShaderMaterial):
		return false
	var sm: ShaderMaterial = mat as ShaderMaterial
	if sm.shader == null or sm.shader.resource_path != CONTACT_SHADOW_SHADER_PATH:
		return false
	var id: int = sm.get_instance_id()
	if not visited.has(id):
		visited[id] = true
		sm.set_shader_parameter("shadow_tint", tint)
		sm.set_shader_parameter("shadow_strength", strength)
		sm.set_shader_parameter("bands", bands)
	return true


func _on_style_profile_changed() -> void:
	if is_inside_tree():
		apply_profile()
