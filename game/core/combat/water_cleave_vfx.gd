class_name WaterCleaveVFX
extends Node3D
## Procedural morphing water simulation for Water's old Abyssal Cleave chakra word (T-072):
## Coalesces as an organic undulating water blob, morphs smoothly into a pressurized
## waterbending cylinder/pseudopod (The Abyss / Avatar style) that sweeps a wide cleave arc,
## then dissolves into returning healing droplets.

const RINGS := 16
const SEGMENTS := 16
const DROPLET_COUNT := 6

const WATER_SHADER_CODE := """
shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_opaque;

uniform vec4 deep_color : source_color = vec4(0.08, 0.36, 0.68, 0.88);
uniform vec4 shallow_color : source_color = vec4(0.28, 0.78, 0.98, 0.92);
uniform vec4 foam_color : source_color = vec4(0.86, 0.98, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.92;
uniform float time_sec = 0.0;
uniform float empowered = 0.0;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.2);
	float wave = sin(UV.x * 18.0 + time_sec * 10.0) * cos(UV.y * 12.0 - time_sec * 7.0) * 0.5 + 0.5;
	// Stepped stylized liquid bands (matches 3D pixel-art rendering spec).
	float band = floor(clamp(fresnel * 1.15 + wave * 0.32, 0.0, 0.99) * 3.0) / 2.0;
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, band);
	float foam = step(0.68, fresnel + wave * 0.25);
	col = mix(col, foam_color.rgb, foam * 0.82);
	ALBEDO = col;
	ROUGHNESS = 0.12;
	METALLIC = 0.05;
	EMISSION = mix(shallow_color.rgb, foam_color.rgb, foam) * (0.45 + fresnel * 0.85 + empowered * 0.35);
	ALPHA = clamp(opacity * (0.72 + fresnel * 0.28), 0.0, 1.0);
}
"""

var cleave_length: float = 3.8
var cleave_radius: float = 0.42
var sweep_radians: float = deg_to_rad(105.0)
var total_duration: float = 0.72
var empowered: bool = false
var water_color: Color = Color(0.32, 0.78, 1.0, 1.0)
var caster: Node3D

var _elapsed: float = 0.0
var _mesh_instance: MeshInstance3D
var _material: ShaderMaterial
var _droplets: Array[MeshInstance3D] = []
var _base_yaw: float = 0.0


static func spawn(parent: Node, origin: Vector3, direction: Vector3, p_length: float,
		p_radius: float, p_color: Color, p_empowered: bool = false, p_caster: Node3D = null) -> WaterCleaveVFX:
	if parent == null:
		return null
	var vfx := WaterCleaveVFX.new()
	vfx.cleave_length = maxf(1.5, p_length)
	vfx.cleave_radius = clampf(p_radius * 0.34, 0.26, 0.65)
	vfx.water_color = p_color
	vfx.empowered = p_empowered
	vfx.caster = p_caster
	parent.add_child(vfx)
	vfx.global_position = origin
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.is_zero_approx():
		flat = Vector3.FORWARD
	else:
		flat = flat.normalized()
	vfx._base_yaw = atan2(-flat.x, -flat.z)
	vfx.rotation.y = vfx._base_yaw - vfx.sweep_radians * 0.5
	return vfx


func _ready() -> void:
	var shader := Shader.new()
	shader.code = WATER_SHADER_CODE
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("deep_color", water_color.darkened(0.45))
	_material.set_shader_parameter("shallow_color", water_color.lightened(0.18))
	_material.set_shader_parameter("foam_color", Color(0.88, 0.98, 1.0, 1.0))
	_material.set_shader_parameter("empowered", 1.0 if empowered else 0.0)

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "MorphingWaterMass"
	_mesh_instance.material_override = _material
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_mesh_instance)

	var drop_mesh := SphereMesh.new()
	drop_mesh.radius = 0.14
	drop_mesh.height = 0.28
	drop_mesh.radial_segments = 8
	drop_mesh.rings = 6
	for i: int in DROPLET_COUNT:
		var d := MeshInstance3D.new()
		d.mesh = drop_mesh
		d.material_override = _material
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(d)
		_droplets.append(d)

	_rebuild_water_mesh(0.0, 0.0)


func _process(delta: float) -> void:
	_elapsed += delta
	var t: float = clampf(_elapsed / maxf(total_duration, 0.01), 0.0, 1.0)
	if t >= 1.0:
		queue_free()
		return

	# Phase 1 (0.0 -> 0.25): organic water blob forms and pulses.
	# Phase 2 (0.25 -> 0.68): morphs smoothly from blob into a sweeping pressurized water cylinder.
	# Phase 3 (0.68 -> 1.0): tapers out while healing droplets curl back toward the caster.
	var morph: float = _smoothstep(0.16, 0.46, t)
	var sweep_t: float = _smoothstep(0.22, 0.72, t)
	var fade: float = 1.0 - _smoothstep(0.72, 1.0, t)

	rotation.y = _base_yaw + lerpf(-sweep_radians * 0.5, sweep_radians * 0.5, sweep_t)

	if _material != null:
		_material.set_shader_parameter("time_sec", _elapsed)
		_material.set_shader_parameter("opacity", fade * 0.94)

	_rebuild_water_mesh(morph, fade)
	_update_droplets(t, morph, fade)


func _rebuild_water_mesh(morph: float, fade: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# Blob length starts as a compact sphere (~0.8m) and elongates into a water cylinder (cleave_length).
	var blob_radius: float = cleave_radius * (1.35 if empowered else 1.18)
	var cur_length: float = lerpf(blob_radius * 2.0, cleave_length, morph)
	var cur_cyl_radius: float = cleave_radius * lerpf(1.22, 0.82, morph) * (0.4 + 0.6 * fade)

	var ring_verts: Array[Array] = []
	for r: int in range(RINGS + 1):
		var v: float = float(r) / float(RINGS) # 0 = rear near caster, 1 = leading water crest
		var phi: float = v * PI
		# Sphere radius profile vs rounded cylinder profile (Abyss water tendril silhouette).
		var sphere_profile: float = sin(phi)
		var cyl_profile: float = 1.0
		if v < 0.12:
			cyl_profile = sin((v / 0.12) * PI * 0.5)
		elif v > 0.84:
			cyl_profile = cos(((v - 0.84) / 0.16) * PI * 0.5)
		# Slight swell at the leading water crest head when extended.
		var crest_bulge: float = 1.0 + 0.24 * morph * exp(-pow((v - 0.78) / 0.14, 2.0))
		var base_rad: float = lerpf(sphere_profile * blob_radius, cyl_profile * cur_cyl_radius * crest_bulge, morph)

		# Longitudinal coordinate: centered when blob, extending forward (-Z) when cylinder.
		var z_blob: float = -cos(phi) * blob_radius - 0.55
		var z_cyl: float = -0.35 - v * cur_length
		var z_pos: float = lerpf(z_blob, z_cyl, morph)

		# Whip-like lateral undulation along the cylinder axis.
		var bend_x: float = sin(v * PI * 1.6 - _elapsed * 14.0) * 0.22 * morph * sin(v * PI)
		var bend_y: float = cos(v * PI * 1.4 - _elapsed * 11.0) * 0.14 * morph * sin(v * PI)

		var row: Array[Dictionary] = []
		for s: int in range(SEGMENTS + 1):
			var u: float = float(s) / float(SEGMENTS)
			var theta: float = u * TAU
			# Organic metaball-like surface ripple stronger during blob phase, smoother streamlines during cylinder.
			var ripple_amp: float = lerpf(0.24, 0.11, morph)
			var ripple: float = 1.0 + ripple_amp * (
				sin(theta * 3.0 + _elapsed * 11.0 + v * 5.0) * 0.6
				+ cos(theta * 2.0 - _elapsed * 8.5 + v * 7.0) * 0.4
			)
			var rad: float = maxf(0.005, base_rad * ripple)
			var pos := Vector3(
				cos(theta) * rad + bend_x,
				sin(theta) * rad + bend_y,
				z_pos
			)
			var nrm := Vector3(cos(theta), sin(theta), -cos(phi) * (1.0 - morph * 0.7)).normalized()
			row.append({"pos": pos, "nrm": nrm, "uv": Vector2(u, v)})
		ring_verts.append(row)

	for r: int in range(RINGS):
		var row0: Array = ring_verts[r]
		var row1: Array = ring_verts[r + 1]
		for s: int in range(SEGMENTS):
			var a: Dictionary = row0[s]
			var b: Dictionary = row1[s]
			var c: Dictionary = row1[s + 1]
			var d: Dictionary = row0[s + 1]

			st.set_normal(a["nrm"])
			st.set_uv(a["uv"])
			st.add_vertex(a["pos"])
			st.set_normal(c["nrm"])
			st.set_uv(c["uv"])
			st.add_vertex(c["pos"])
			st.set_normal(b["nrm"])
			st.set_uv(b["uv"])
			st.add_vertex(b["pos"])

			st.set_normal(a["nrm"])
			st.set_uv(a["uv"])
			st.add_vertex(a["pos"])
			st.set_normal(d["nrm"])
			st.set_uv(d["uv"])
			st.add_vertex(d["pos"])
			st.set_normal(c["nrm"])
			st.set_uv(c["uv"])
			st.add_vertex(c["pos"])

	_mesh_instance.mesh = st.commit()


func _update_droplets(t: float, morph: float, fade: float) -> void:
	for i: int in _droplets.size():
		var d: MeshInstance3D = _droplets[i]
		var phase: float = float(i) / float(DROPLET_COUNT) * TAU + _elapsed * 6.5
		var along: float = lerpf(0.3, cleave_length * (0.35 + 0.11 * float(i)), morph)
		if t > 0.62:
			# Curl back toward the caster as healing mist droplets.
			var return_t: float = _smoothstep(0.62, 1.0, t)
			along = lerpf(along, 0.1, return_t)
		var orbit_r: float = cleave_radius * (1.35 + 0.35 * sin(phase * 1.7))
		d.position = Vector3(cos(phase) * orbit_r, sin(phase) * orbit_r * 0.65, -along)
		var s: float = maxf(0.05, (0.65 + 0.35 * sin(phase)) * fade)
		d.scale = Vector3.ONE * s


static func _smoothstep(edge0: float, edge1: float, x: float) -> float:
	var k: float = clampf((x - edge0) / maxf(edge1 - edge0, 0.0001), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)
