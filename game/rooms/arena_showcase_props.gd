class_name ArenaShowcaseProps
extends Node3D
## Builds the Twilight Shrine Courtyard props inside the starting combat arena so every
## visual rendering technique is unmistakably showcased while preserving an uncluttered
## central combat floor (Songs of Conquest tactical readability):
## - T3ssel8r stepped stone pillars, wall buttresses, gateway arch, wet stone curbs
## - The Last Night warm amber braziers + cool cyan spirit obelisks + doorway spotlight
## - Stylized color-banded water canals (stylized_water.gdshader + low-octave Perlin noise)
## - Swirling volumetric magical mist FogVolumes (magical_mist.gdshader + base OmniLights)
## - Screen-space heat haze & arcane shimmer plumes (screen_space_distortion.gdshader)
## - Baked ReflectionProbe + static indirect bounce lights (toggleable BakedLightingRoot)

const WATER_SHADER_PATH := "res://render/stylized_water.gdshader"
const MIST_SHADER_PATH := "res://render/magical_mist.gdshader"
const DISTORTION_SHADER_PATH := "res://render/screen_space_distortion.gdshader"
const CONTACT_SHADOW_SHADER_PATH := "res://render/contact_shadow.gdshader"

const MAT_STONE_PATH := "res://render/materials/stone_architecture.tres"
const MAT_MOSS_PATH := "res://render/materials/moss_column.tres"
const MAT_BRASS_PATH := "res://render/materials/brass_accent.tres"
const MAT_IRON_PATH := "res://render/materials/dark_iron_brazier.tres"
const MAT_EMBER_PATH := "res://render/materials/emissive_lantern_amber.tres"
const MAT_CYAN_PATH := "res://render/materials/emissive_rune_cyan.tres"

var architecture_root: Node3D
var local_lights_root: Node3D
var baked_lighting_root: Node3D
var volumetric_mist_root: Node3D
var distortion_root: Node3D
var water_root: Node3D

var _mat_stone: StylizedMaterial
var _mat_wet_curb: StylizedMaterial
var _mat_moss: StylizedMaterial
var _mat_brass: StylizedMaterial
var _mat_iron: StylizedMaterial
var _mat_ember: StylizedMaterial
var _mat_cyan: StylizedMaterial
var _mat_basin_bed: StylizedMaterial
var _mat_contact_shadow: ShaderMaterial

var _flicker_lights: Array[Dictionary] = []
var _floating_runes: Array[Dictionary] = []
var _time_acc: float = 0.0


func _ready() -> void:
	_load_materials()
	_create_roots()
	_build_architecture()
	_build_water_canals()
	_build_braziers_and_obelisks()
	_build_volumetric_mist()
	_build_distortion_plumes()
	_build_baked_lighting()


func _process(delta: float) -> void:
	_time_acc += delta
	for entry: Dictionary in _flicker_lights:
		var light: OmniLight3D = entry["light"] as OmniLight3D
		if light == null:
			continue
		var base_e: float = float(entry["base_energy"])
		var phase: float = float(entry["phase"])
		var wave: float = sin(_time_acc * 5.2 + phase) * 0.08 + sin(_time_acc * 11.7 + phase * 1.9) * 0.05
		light.light_energy = base_e * (1.0 + wave)

	for entry: Dictionary in _floating_runes:
		var node: Node3D = entry["node"] as Node3D
		if node == null:
			continue
		var base_y: float = float(entry["base_y"])
		var phase: float = float(entry["phase"])
		node.position.y = base_y + sin(_time_acc * 2.1 + phase) * 0.08
		node.rotation.y = _time_acc * 0.65 + phase


func _load_materials() -> void:
	_mat_stone = _load_stylized(MAT_STONE_PATH, Color(0.54, 0.54, 0.58, 1.0))
	_mat_wet_curb = _mat_stone.duplicate() as StylizedMaterial
	_mat_wet_curb.base_color = Color(0.42, 0.45, 0.52, 1.0)
	_mat_wet_curb.wetness_amount = 0.88
	_mat_wet_curb.wetness_roughness = 0.07
	_mat_wet_curb.wetness_darken = 0.34
	_mat_wet_curb.wetness_specular_boost = 0.7

	_mat_moss = _load_stylized(MAT_MOSS_PATH, Color(0.36, 0.48, 0.42, 1.0))
	_mat_brass = _load_stylized(MAT_BRASS_PATH, Color(0.84, 0.68, 0.36, 1.0))
	_mat_iron = _load_stylized(MAT_IRON_PATH, Color(0.24, 0.26, 0.32, 1.0))
	_mat_ember = _load_stylized(MAT_EMBER_PATH, Color(1.0, 0.72, 0.32, 1.0))
	_mat_cyan = _load_stylized(MAT_CYAN_PATH, Color(0.38, 0.92, 1.0, 1.0))

	_mat_basin_bed = StylizedMaterial.new()
	_mat_basin_bed.base_color = Color(0.06, 0.11, 0.19, 1.0)
	_mat_basin_bed.roughness = 0.14
	_mat_basin_bed.wetness_amount = 1.0
	_mat_basin_bed.wetness_roughness = 0.065
	_mat_basin_bed.edge_strength = 0.0

	_mat_contact_shadow = ShaderMaterial.new()
	if ResourceLoader.exists(CONTACT_SHADOW_SHADER_PATH):
		_mat_contact_shadow.shader = load(CONTACT_SHADOW_SHADER_PATH) as Shader
	_mat_contact_shadow.set_shader_parameter("shadow_tint", Color(0.18, 0.24, 0.46, 1.0))
	_mat_contact_shadow.set_shader_parameter("shadow_strength", 0.52)
	_mat_contact_shadow.set_shader_parameter("bands", 2)


func _load_stylized(path: String, fallback_col: Color) -> StylizedMaterial:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is StylizedMaterial:
			return res as StylizedMaterial
	var m := StylizedMaterial.new()
	m.base_color = fallback_col
	return m


func _create_roots() -> void:
	architecture_root = _make_group("Architecture")
	local_lights_root = _make_group("LocalLights")
	baked_lighting_root = _make_group("BakedLightingRig")
	volumetric_mist_root = _make_group("VolumetricMist")
	distortion_root = _make_group("ScreenSpaceDistortion")
	water_root = _make_group("WaterCanals")


func _make_group(group_name: String) -> Node3D:
	var n := Node3D.new()
	n.name = group_name
	add_child(n)
	return n


func _build_architecture() -> void:
	# 1. Northern Shrine Torii / Gateway Arch framing the locked Door at (0, 1, -10).
	for side: float in [-1.0, 1.0]:
		var x: float = side * 2.25
		_add_box(architecture_root, "GateBase_%s" % ("L" if side < 0.0 else "R"), Vector3(1.15, 0.36, 1.15), Vector3(x, 0.18, -9.15), _mat_wet_curb)
		_add_box(architecture_root, "GatePillar_%s" % ("L" if side < 0.0 else "R"), Vector3(0.68, 3.35, 0.68), Vector3(x, 1.85, -9.15), _mat_stone)
		_add_box(architecture_root, "GateCollar_%s" % ("L" if side < 0.0 else "R"), Vector3(0.84, 0.22, 0.84), Vector3(x, 3.25, -9.15), _mat_brass)
		_add_box(architecture_root, "GateRune_%s" % ("L" if side < 0.0 else "R"), Vector3(0.24, 0.72, 0.74), Vector3(x, 2.05, -9.15), _mat_ember, false)
		_add_contact_shadow(architecture_root, Vector3(x, 0.02, -9.15), Vector2(1.9, 1.9))

	# Double overhanging lintel beams above the northern gateway.
	_add_box(architecture_root, "GateLowerBeam", Vector3(5.8, 0.34, 0.82), Vector3(0.0, 3.45, -9.15), _mat_iron)
	_add_box(architecture_root, "GateUpperCap", Vector3(6.8, 0.44, 1.12), Vector3(0.0, 3.84, -9.15), _mat_stone)
	_add_box(architecture_root, "GateCrest", Vector3(1.1, 0.28, 0.92), Vector3(0.0, 3.46, -9.05), _mat_ember, false)

	# 2. Wall Buttresses along West, East, and South walls (SSAO crevices + dynamic shadow relief).
	for z_pos: float in [-6.0, 0.0, 6.0]:
		for side: float in [-1.0, 1.0]:
			var wx: float = side * 12.15
			_add_box(architecture_root, "ButtressBase", Vector3(1.1, 0.4, 1.2), Vector3(wx, 0.2, z_pos), _mat_wet_curb)
			_add_box(architecture_root, "ButtressShaft", Vector3(0.8, 2.55, 0.9), Vector3(wx, 1.45, z_pos), _mat_stone)
			_add_box(architecture_root, "ButtressCap", Vector3(1.0, 0.28, 1.1), Vector3(wx, 2.82, z_pos), _mat_moss)

	# 3. Raised courtyard stone border curbs (T3ssel8r crisp bevel edges + wet reflection framing).
	_add_box(architecture_root, "WestCurb", Vector3(0.65, 0.14, 18.6), Vector3(-11.4, 0.07, 0.0), _mat_wet_curb)
	_add_box(architecture_root, "EastCurb", Vector3(0.65, 0.14, 18.6), Vector3(11.4, 0.07, 0.0), _mat_wet_curb)
	_add_box(architecture_root, "SouthCurb", Vector3(23.4, 0.14, 0.65), Vector3(0.0, 0.07, 8.95), _mat_wet_curb)

	# 4. Flush tactical combat arena inlay strips (Songs of Conquest readable combat zone).
	var inlay_mat: StylizedMaterial = _mat_wet_curb.duplicate() as StylizedMaterial
	inlay_mat.base_color = Color(0.46, 0.50, 0.58, 1.0)
	inlay_mat.edge_strength = 0.55
	inlay_mat.wetness_amount = 0.65
	_add_box(architecture_root, "ArenaFrameN", Vector3(12.2, 0.03, 0.24), Vector3(0.0, 0.015, -5.2), inlay_mat, false)
	_add_box(architecture_root, "ArenaFrameS", Vector3(12.2, 0.03, 0.24), Vector3(0.0, 0.015, 5.2), inlay_mat, false)
	_add_box(architecture_root, "ArenaFrameW", Vector3(0.24, 0.03, 10.6), Vector3(-6.1, 0.015, 0.0), inlay_mat, false)
	_add_box(architecture_root, "ArenaFrameE", Vector3(0.24, 0.03, 10.6), Vector3(6.1, 0.015, 0.0), inlay_mat, false)

	# 5. Four Courtyard Lantern Plinths & Stone Columns (outside the 6.5 spawn ring, well inside camera view).
	var brazier_coords: Array[Vector3] = [
		Vector3(-8.4, 0.0, -3.6),
		Vector3(8.4, 0.0, -3.6),
		Vector3(-8.4, 0.0, 4.0),
		Vector3(8.4, 0.0, 4.0),
	]
	for idx: int in range(brazier_coords.size()):
		var p: Vector3 = brazier_coords[idx]
		_add_box(architecture_root, "PlinthLower_%d" % idx, Vector3(1.45, 0.28, 1.45), p + Vector3(0.0, 0.14, 0.0), _mat_wet_curb)
		_add_box(architecture_root, "PlinthShaft_%d" % idx, Vector3(0.88, 1.05, 0.88), p + Vector3(0.0, 0.80, 0.0), _mat_moss)
		_add_box(architecture_root, "PlinthTop_%d" % idx, Vector3(1.12, 0.20, 1.12), p + Vector3(0.0, 1.42, 0.0), _mat_stone)
		_add_box(architecture_root, "BrazierBowl_%d" % idx, Vector3(0.86, 0.26, 0.86), p + Vector3(0.0, 1.65, 0.0), _mat_iron)
		_add_box(architecture_root, "BrazierTrim_%d" % idx, Vector3(0.94, 0.08, 0.94), p + Vector3(0.0, 1.78, 0.0), _mat_brass)
		_add_contact_shadow(architecture_root, p + Vector3(0.0, 0.02, 0.0), Vector2(2.35, 2.35))

	# 6. Two Tall Spirit Rune Obelisks beside the northern reflecting basins.
	for side: float in [-1.0, 1.0]:
		var ox: float = side * 4.35
		var oz: float = -7.65
		_add_box(architecture_root, "ObeliskBase", Vector3(1.18, 0.26, 1.18), Vector3(ox, 0.13, oz), _mat_wet_curb)
		_add_box(architecture_root, "ObeliskBody", Vector3(0.62, 2.15, 0.62), Vector3(ox, 1.32, oz), _mat_iron)
		_add_box(architecture_root, "ObeliskCap", Vector3(0.42, 0.36, 0.42), Vector3(ox, 2.55, oz), _mat_stone)
		_add_contact_shadow(architecture_root, Vector3(ox, 0.02, oz), Vector2(1.9, 1.9))


func _build_water_canals() -> void:
	# Low-octave seamless Perlin noise textures for the user's stylized water shader.
	var wave_noise := FastNoiseLite.new()
	wave_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	wave_noise.fractal_octaves = 2
	wave_noise.frequency = 0.018
	wave_noise.seed = 41
	var wave_tex := NoiseTexture2D.new()
	wave_tex.width = 256
	wave_tex.height = 256
	wave_tex.seamless = true
	wave_tex.noise = wave_noise

	var surface_noise := FastNoiseLite.new()
	surface_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	surface_noise.fractal_octaves = 2
	surface_noise.frequency = 0.032
	surface_noise.seed = 97
	var surface_tex := NoiseTexture2D.new()
	surface_tex.width = 256
	surface_tex.height = 256
	surface_tex.seamless = true
	surface_tex.noise = surface_noise

	var water_mat := ShaderMaterial.new()
	if ResourceLoader.exists(WATER_SHADER_PATH):
		water_mat.shader = load(WATER_SHADER_PATH) as Shader
	water_mat.render_priority = 5
	water_mat.set_shader_parameter("time_speed", 0.35)
	water_mat.set_shader_parameter("surface_speed", 0.45)
	water_mat.set_shader_parameter("spin", 0.12)
	water_mat.set_shader_parameter("brightness", 1.24)
	water_mat.set_shader_parameter("color_intensity", 0.18)
	water_mat.set_shader_parameter("horizontal_frequency", 2.2)
	water_mat.set_shader_parameter("vertical_frequency", 1.4)
	water_mat.set_shader_parameter("size", 2.75)
	water_mat.set_shader_parameter("banding_bias", 0.62)
	water_mat.set_shader_parameter("wave_texture", wave_tex)
	water_mat.set_shader_parameter("noise_texture", surface_tex)
	water_mat.set_shader_parameter("wave_height", 0.05)
	water_mat.set_shader_parameter("texture_height", 0.035)
	water_mat.set_shader_parameter("color1", Color(0.62, 0.90, 1.0, 1.0))
	water_mat.set_shader_parameter("color2", Color(0.24, 0.66, 0.98, 1.0))
	water_mat.set_shader_parameter("color3", Color(0.08, 0.42, 0.86, 1.0))
	water_mat.set_shader_parameter("color4", Color(0.04, 0.24, 0.68, 1.0))

	# Two North-flanking shrine reflecting pools (cleanly outside the central 6.5 combat spawn ring).
	var basin_specs: Array[Dictionary] = [
		{"name": "NorthWestBasin", "center": Vector3(-7.7, 0.0, -7.65), "size": Vector2(5.2, 2.35)},
		{"name": "NorthEastBasin", "center": Vector3(7.7, 0.0, -7.65), "size": Vector2(5.2, 2.35)},
	]

	for spec: Dictionary in basin_specs:
		var center: Vector3 = spec["center"] as Vector3
		var sz: Vector2 = spec["size"] as Vector2
		var bname: String = String(spec["name"])

		# Stone curbs framing the reflecting pool (stay visible in architecture_root).
		var curb_h: float = 0.16
		var curb_t: float = 0.26
		_add_box(architecture_root, "%s_CurbN" % bname, Vector3(sz.x + curb_t * 2.0, curb_h, curb_t), center + Vector3(0.0, curb_h * 0.5, -sz.y * 0.5 - curb_t * 0.5), _mat_wet_curb)
		_add_box(architecture_root, "%s_CurbS" % bname, Vector3(sz.x + curb_t * 2.0, curb_h, curb_t), center + Vector3(0.0, curb_h * 0.5, sz.y * 0.5 + curb_t * 0.5), _mat_wet_curb)
		_add_box(architecture_root, "%s_CurbW" % bname, Vector3(curb_t, curb_h, sz.y), center + Vector3(-sz.x * 0.5 - curb_t * 0.5, curb_h * 0.5, 0.0), _mat_wet_curb)
		_add_box(architecture_root, "%s_CurbE" % bname, Vector3(curb_t, curb_h, sz.y), center + Vector3(sz.x * 0.5 + curb_t * 0.5, curb_h * 0.5, 0.0), _mat_wet_curb)

		# Deep dark basin bed directly under the additive color-banded water surface.
		_add_box(architecture_root, "%s_Bed" % bname, Vector3(sz.x, 0.04, sz.y), center + Vector3(0.0, 0.02, 0.0), _mat_basin_bed, false)

		# Subdivided water mesh using stylized_water.gdshader (toggled via water_root).
		var water_mi := MeshInstance3D.new()
		water_mi.name = "%s_WaterSurface" % bname
		var plane := PlaneMesh.new()
		plane.size = sz
		plane.subdivide_width = 32
		plane.subdivide_depth = 14
		water_mi.mesh = plane
		water_mi.material_override = water_mat
		water_mi.position = center + Vector3(0.0, 0.095, 0.0)
		water_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		water_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		water_root.add_child(water_mi)


func _build_braziers_and_obelisks() -> void:
	# 4 Warm Amber Braziers (HDR emissive flames + dynamic shadow-casting warm OmniLights).
	var brazier_specs: Array[Dictionary] = [
		{"pos": Vector3(-8.4, 0.0, -3.6), "shadow": true, "phase": 0.0},
		{"pos": Vector3(8.4, 0.0, -3.6), "shadow": true, "phase": 1.6},
		{"pos": Vector3(-8.4, 0.0, 4.0), "shadow": false, "phase": 3.1},
		{"pos": Vector3(8.4, 0.0, 4.0), "shadow": false, "phase": 4.7},
	]
	for idx: int in range(brazier_specs.size()):
		var p: Vector3 = brazier_specs[idx]["pos"] as Vector3
		var casts_shadow: bool = bool(brazier_specs[idx]["shadow"])
		var phase: float = float(brazier_specs[idx]["phase"])

		# Stylized HDR flame core (octahedron crystal look that catches restrained bloom).
		var flame := MeshInstance3D.new()
		flame.name = "BrazierFlame_%d" % idx
		var flame_mesh := SphereMesh.new()
		flame_mesh.radius = 0.28
		flame_mesh.height = 0.68
		flame_mesh.radial_segments = 6
		flame_mesh.rings = 3
		flame.mesh = flame_mesh
		flame.material_override = _mat_ember
		flame.position = p + Vector3(0.0, 2.05, 0.0)
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		architecture_root.add_child(flame)
		_floating_runes.append({"node": flame, "base_y": 2.05, "phase": phase})

		var light := OmniLight3D.new()
		light.name = "BrazierLight_%d" % idx
		light.position = p + Vector3(0.0, 2.35, 0.0)
		light.light_color = Color(1.0, 0.58, 0.22, 1.0)
		light.light_energy = 3.2
		light.light_indirect_energy = 1.6
		light.light_volumetric_fog_energy = 2.6
		light.omni_range = 10.5
		light.omni_attenuation = 1.35
		light.shadow_enabled = casts_shadow
		light.shadow_bias = 0.06
		light.shadow_blur = 1.25
		local_lights_root.add_child(light)
		_flicker_lights.append({"light": light, "base_energy": 3.2, "phase": phase})

	# 2 Cool Cyan Spirit Rune Obelisks (contrasting cool atmospheric light pools + HDR emissive crystals).
	for side_idx: int in range(2):
		var side: float = -1.0 if side_idx == 0 else 1.0
		var ox: float = side * 4.35
		var oz: float = -7.65

		_add_box(architecture_root, "ObeliskRuneStrip_%d" % side_idx, Vector3(0.68, 0.22, 0.68), Vector3(ox, 1.78, oz), _mat_cyan, false)

		var orb := MeshInstance3D.new()
		orb.name = "SpiritCrystal_%d" % side_idx
		var orb_mesh := BoxMesh.new()
		orb_mesh.size = Vector3(0.32, 0.42, 0.32)
		orb.mesh = orb_mesh
		orb.material_override = _mat_cyan
		orb.position = Vector3(ox, 3.05, oz)
		orb.rotation_degrees = Vector3(25.0, 45.0, 25.0)
		orb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		orb.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		architecture_root.add_child(orb)
		_floating_runes.append({"node": orb, "base_y": 3.05, "phase": float(side_idx) * 2.4})

		var cyan_light := OmniLight3D.new()
		cyan_light.name = "SpiritLight_%d" % side_idx
		cyan_light.position = Vector3(ox, 2.35, oz + 0.55)
		cyan_light.light_color = Color(0.24, 0.88, 1.0, 1.0)
		cyan_light.light_energy = 2.85
		cyan_light.light_indirect_energy = 1.7
		cyan_light.light_volumetric_fog_energy = 3.0
		cyan_light.omni_range = 9.8
		cyan_light.omni_attenuation = 1.3
		cyan_light.shadow_enabled = true
		cyan_light.shadow_bias = 0.06
		local_lights_root.add_child(cyan_light)

	# Northern Shrine Gateway Dramatic Spotlight (casts a clear volumetric light shaft & 3D shadow pool).
	var gate_spot := SpotLight3D.new()
	gate_spot.name = "GatewaySpotLight"
	gate_spot.position = Vector3(0.0, 4.8, -8.2)
	gate_spot.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	gate_spot.light_color = Color(1.0, 0.78, 0.46, 1.0)
	gate_spot.light_energy = 5.4
	gate_spot.light_indirect_energy = 1.5
	gate_spot.light_volumetric_fog_energy = 4.2
	gate_spot.spot_range = 12.5
	gate_spot.spot_angle = 36.0
	gate_spot.spot_angle_attenuation = 0.65
	gate_spot.shadow_enabled = true
	gate_spot.shadow_bias = 0.05
	local_lights_root.add_child(gate_spot)


func _build_volumetric_mist() -> void:
	var mist_noise := FastNoiseLite.new()
	mist_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	mist_noise.fractal_octaves = 2
	mist_noise.frequency = 0.025
	mist_noise.seed = 133
	var mist_noise_tex := NoiseTexture2D.new()
	mist_noise_tex.width = 256
	mist_noise_tex.height = 256
	mist_noise_tex.seamless = true
	mist_noise_tex.noise = mist_noise

	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(0.0, 0.0, 0.0, 1.0),
		Color(1.0, 1.0, 1.0, 1.0),
		Color(0.85, 0.85, 0.85, 1.0),
		Color(0.0, 0.0, 0.0, 1.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad

	var mist_mat := ShaderMaterial.new()
	if ResourceLoader.exists(MIST_SHADER_PATH):
		mist_mat.shader = load(MIST_SHADER_PATH) as Shader
	mist_mat.set_shader_parameter("noise_tex", mist_noise_tex)
	mist_mat.set_shader_parameter("noise_scale", 1.55)
	mist_mat.set_shader_parameter("grad_tex", grad_tex)
	mist_mat.set_shader_parameter("grad_scale", 1.0)
	mist_mat.set_shader_parameter("density_scale", 1.85)
	mist_mat.set_shader_parameter("rotation_speed", 0.28)
	mist_mat.set_shader_parameter("rotate_with_height", 0.95)
	mist_mat.set_shader_parameter("rotation_pivot", Vector2(0.5, 0.5))
	mist_mat.set_shader_parameter("albedo_color_a", Color(0.16, 0.42, 0.98, 1.0))
	mist_mat.set_shader_parameter("albedo_color_b", Color(0.22, 0.96, 0.82, 1.0))
	mist_mat.set_shader_parameter("emission_color", Color(0.10, 0.38, 0.64, 1.0))

	# Two swirling magical mist vortexes centered over the North-West and North-East water basins,
	# each paired with an OmniLight3D at its base/center as recommended by magical_mist.gdshader.
	for side_idx: int in range(2):
		var side: float = -1.0 if side_idx == 0 else 1.0
		var center := Vector3(side * 7.6, 1.45, -7.65)

		var fog_vol := FogVolume.new()
		fog_vol.name = "MagicalMistVolume_%d" % side_idx
		fog_vol.shape = RenderingServer.FOG_VOLUME_SHAPE_BOX
		fog_vol.size = Vector3(5.0, 2.8, 3.6)
		fog_vol.position = center
		fog_vol.material = mist_mat
		volumetric_mist_root.add_child(fog_vol)

		var core_light := OmniLight3D.new()
		core_light.name = "MistCoreLight_%d" % side_idx
		core_light.position = Vector3(center.x, 0.55, center.z)
		core_light.light_color = Color(0.22, 0.82, 1.0, 1.0)
		core_light.light_energy = 2.4
		core_light.light_volumetric_fog_energy = 3.8
		core_light.omni_range = 6.8
		core_light.shadow_enabled = false
		volumetric_mist_root.add_child(core_light)


func _build_distortion_plumes() -> void:
	var dist_noise := FastNoiseLite.new()
	dist_noise.noise_type = FastNoiseLite.TYPE_PERLIN
	dist_noise.fractal_octaves = 2
	dist_noise.frequency = 0.04
	dist_noise.seed = 211
	var dist_tex := NoiseTexture2D.new()
	dist_tex.width = 128
	dist_tex.height = 128
	dist_tex.seamless = true
	dist_tex.noise = dist_noise

	var heat_mat := ShaderMaterial.new()
	if ResourceLoader.exists(DISTORTION_SHADER_PATH):
		heat_mat.shader = load(DISTORTION_SHADER_PATH) as Shader
	heat_mat.render_priority = 22
	heat_mat.set_shader_parameter("noise_tex", dist_tex)
	heat_mat.set_shader_parameter("distortion_strength", 0.018)
	heat_mat.set_shader_parameter("scroll_speed", 0.72)
	heat_mat.set_shader_parameter("noise_scale", 2.2)
	heat_mat.set_shader_parameter("tint_color", Color(1.0, 0.74, 0.42, 1.0))
	heat_mat.set_shader_parameter("tint_strength", 0.14)
	heat_mat.set_shader_parameter("billboard_enabled", true)

	var arcane_mat := heat_mat.duplicate() as ShaderMaterial
	arcane_mat.set_shader_parameter("distortion_strength", 0.016)
	arcane_mat.set_shader_parameter("scroll_speed", 0.48)
	arcane_mat.set_shader_parameter("tint_color", Color(0.32, 0.92, 1.0, 1.0))
	arcane_mat.set_shader_parameter("tint_strength", 0.05)

	var heat_positions: Array[Vector3] = [
		Vector3(-8.4, 2.75, -3.6),
		Vector3(8.4, 2.75, -3.6),
		Vector3(-8.4, 2.75, 4.0),
		Vector3(8.4, 2.75, 4.0),
	]
	for idx: int in range(heat_positions.size()):
		var q := MeshInstance3D.new()
		q.name = "HeatHaze_%d" % idx
		var quad := QuadMesh.new()
		quad.size = Vector2(1.55, 2.15)
		q.mesh = quad
		q.material_override = heat_mat
		q.position = heat_positions[idx]
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		distortion_root.add_child(q)

	for side_idx: int in range(2):
		var side: float = -1.0 if side_idx == 0 else 1.0
		var q := MeshInstance3D.new()
		q.name = "ArcaneShimmer_%d" % side_idx
		var quad := QuadMesh.new()
		quad.size = Vector2(2.6, 2.1)
		q.mesh = quad
		q.material_override = arcane_mat
		q.position = Vector3(side * 6.0, 1.65, -7.25)
		q.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		q.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		distortion_root.add_child(q)


func _build_baked_lighting() -> void:
	# 1. Courtyard-wide ReflectionProbe capturing shrine architecture + lanterns once at load
	#    for baked cubemap specular & wet-stone reflections.
	var probe := ReflectionProbe.new()
	probe.name = "CourtyardReflectionProbe"
	probe.position = Vector3(0.0, 2.8, 0.0)
	probe.size = Vector3(28.0, 10.0, 23.0)
	probe.box_projection = true
	probe.interior = false
	probe.intensity = 1.05
	probe.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	probe.ambient_color = Color(0.24, 0.30, 0.48, 1.0)
	probe.ambient_color_energy = 0.55
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	baked_lighting_root.add_child(probe)

	# 2. Static baked architectural radiosity bounce fills (BAKE_STATIC) simulating warm stone
	#    brazier bounce and cool northern water-basin bounce across the courtyard.
	var bounce_specs: Array[Dictionary] = [
		{"name": "BakedWarmBounceW", "pos": Vector3(-7.6, 0.85, 0.2), "col": Color(0.96, 0.62, 0.34), "energy": 0.65, "range": 11.5},
		{"name": "BakedWarmBounceE", "pos": Vector3(7.6, 0.85, 0.2), "col": Color(0.96, 0.62, 0.34), "energy": 0.65, "range": 11.5},
		{"name": "BakedCoolWaterBounceN", "pos": Vector3(0.0, 1.1, -6.8), "col": Color(0.28, 0.64, 0.96), "energy": 0.72, "range": 12.5},
		{"name": "BakedSkyFillCenter", "pos": Vector3(0.0, 5.2, 2.0), "col": Color(0.46, 0.58, 0.88), "energy": 0.48, "range": 16.0},
	]
	for spec: Dictionary in bounce_specs:
		var fill := OmniLight3D.new()
		fill.name = String(spec["name"])
		fill.position = spec["pos"] as Vector3
		fill.light_color = spec["col"] as Color
		fill.light_energy = float(spec["energy"])
		fill.omni_range = float(spec["range"])
		fill.omni_attenuation = 1.2
		fill.light_bake_mode = Light3D.BAKE_STATIC
		fill.shadow_enabled = false
		fill.light_volumetric_fog_energy = 0.0
		baked_lighting_root.add_child(fill)


func _add_box(parent: Node3D, node_name: String, box_size: Vector3, pos: Vector3, mat: Material, cast_shadows: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var mesh := BoxMesh.new()
	mesh.size = box_size
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _add_contact_shadow(parent: Node3D, pos: Vector3, quad_size: Vector2) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "PropContactShadow"
	var quad := QuadMesh.new()
	quad.size = quad_size
	quad.orientation = PlaneMesh.FACE_Y
	mi.mesh = quad
	mi.material_override = _mat_contact_shadow
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)
	return mi
