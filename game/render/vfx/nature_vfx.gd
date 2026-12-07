class_name NatureVfx
extends RefCounted
## T-126: builds the nature materials and the reusable pieces made from them (hit particles, a
## smear ribbon). Effects call these instead of writing their own shader setup, so every attack
## effect shares one look.

const SURFACE_SHADER: Shader = preload("res://render/shaders/vfx/nature_surface.gdshader")
const SMEAR_SHADER: Shader = preload("res://render/shaders/vfx/nature_smear.gdshader")
const BURST_SHADER: Shader = preload("res://render/shaders/vfx/nature_burst.gdshader")
const PARTICLE_SHADER: Shader = preload("res://render/shaders/vfx/nature_particle.gdshader")


static func _material(shader: Shader, profile: CombatFeedbackProfile, effect_seed: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	if profile != null:
		profile.apply_ink_style(material)
	material.set_shader_parameter("seed", effect_seed)
	return material


## For meshes: projectiles, orbs, shells. Drive `time_sec` from the effect's own clock.
static func surface_material(style: NatureVfxStyle, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> ShaderMaterial:
	var material := _material(SURFACE_SHADER, profile, effect_seed)
	style.apply_surface(material)
	return material


## For ribbons (see ribbon_mesh). Drive `progress` 0..1 over the stroke's life.
static func smear_material(style: NatureVfxStyle, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> ShaderMaterial:
	var material := _material(SMEAR_SHADER, profile, effect_seed)
	style.apply_material(material)
	return material


## For a camera-facing quad at the contact point. Drive `progress` 0..1; set `hit_direction`.
static func burst_material(style: NatureVfxStyle, heavy: bool, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> ShaderMaterial:
	var material := _material(BURST_SHADER, profile, effect_seed)
	style.apply_burst(material, heavy)
	material.set_shader_parameter("progress", 0.0)
	return material


static func particle_material(style: NatureVfxStyle, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> ShaderMaterial:
	var material := _material(PARTICLE_SHADER, profile, effect_seed)
	style.apply_particles(material)
	return material


## A one-shot spray of the nature's particles from `position` along `direction`. The node frees
## itself when the last particle dies. Returns null when the style has no particles.
static func spawn_hit_particles(parent: Node, position: Vector3, direction: Vector3, style: NatureVfxStyle, heavy: bool, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> GPUParticles3D:
	var count: int = style.particle_count_for(heavy)
	if count <= 0 or parent == null or not parent.is_inside_tree():
		return null
	var particles := GPUParticles3D.new()
	particles.top_level = true
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.amount = count
	particles.lifetime = style.particle_lifetime
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.local_coords = false
	# Covers the whole flight, so the spray is never culled as it leaves the origin.
	var reach: float = style.particle_speed.y * style.particle_lifetime + 1.0
	particles.visibility_aabb = AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)
	var process := ParticleProcessMaterial.new()
	var aim: Vector3 = direction.normalized() if direction.is_finite() and not direction.is_zero_approx() else Vector3.UP
	process.direction = aim
	process.spread = style.particle_spread
	process.initial_velocity_min = style.particle_speed.x
	process.initial_velocity_max = style.particle_speed.y
	process.gravity = style.particle_gravity
	process.damping_min = style.particle_damping
	process.damping_max = style.particle_damping
	process.scale_min = style.particle_size.x
	process.scale_max = style.particle_size.y
	process.lifetime_randomness = 0.35
	process.particle_flag_align_y = true
	particles.process_material = process
	var quad := QuadMesh.new()
	quad.size = Vector2(2.0, 2.0)
	var material := particle_material(style, profile, effect_seed)
	material.render_priority = 11
	quad.material = material
	particles.draw_pass_1 = quad
	parent.add_child(particles)
	particles.global_position = position
	particles.finished.connect(particles.queue_free)
	particles.restart()
	return particles


## A flat arc ribbon for nature_smear: UV.x runs along the sweep, UV.y from the inner to the outer
## edge. It lies in the XZ plane, centred on the origin, sweeping from -sweep/2 to +sweep/2 around
## forward (-Z). `sweep` is in radians.
static func ribbon_mesh(radius: float, width: float, sweep: float, segments: int = 24) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var indices := PackedInt32Array()
	var steps: int = maxi(segments, 2)
	for i: int in range(steps + 1):
		var t: float = float(i) / float(steps)
		var angle: float = lerpf(-sweep * 0.5, sweep * 0.5, t)
		var out := Vector3(sin(angle), 0.0, -cos(angle))
		vertices.append(out * (radius - width * 0.5))
		vertices.append(out * (radius + width * 0.5))
		uvs.append(Vector2(t, 0.0))
		uvs.append(Vector2(t, 1.0))
		normals.append(Vector3.UP)
		normals.append(Vector3.UP)
		if i < steps:
			var base: int = i * 2
			indices.append_array(PackedInt32Array([base, base + 1, base + 2, base + 1, base + 3, base + 2]))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
