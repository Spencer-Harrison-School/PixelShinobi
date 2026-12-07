class_name NatureVfx
extends RefCounted
## T-126: builds the nature materials and the reusable pieces made from them (hit particles, the
## hit's shockwave and light flash, a smear ribbon). Effects call these instead of writing their
## own shader setup, so every attack effect shares one look.

const SURFACE_SHADER: Shader = preload("res://render/shaders/vfx/nature_surface.gdshader")
const SMEAR_SHADER: Shader = preload("res://render/shaders/vfx/nature_smear.gdshader")
const BURST_SHADER: Shader = preload("res://render/shaders/vfx/nature_burst.gdshader")
const PARTICLE_SHADER: Shader = preload("res://render/shaders/vfx/nature_particle.gdshader")
const SHOCKWAVE_SHADER: Shader = preload("res://render/shaders/vfx/nature_shockwave.gdshader")
## Group name of the nodes attach_* adds under a burst quad.
const EXTRA_GROUP := &"nature_vfx_extra"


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


static func particle_material(style: NatureVfxStyle, layer: NatureVfxParticleLayer, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> ShaderMaterial:
	var material := _material(PARTICLE_SHADER, profile, effect_seed)
	style.apply_material(material)
	layer.apply(material)
	return material


## One one-shot emitter per particle layer of the style, thrown from `position` along
## `direction`. Each frees itself when its last particle dies.
static func spawn_hit_particles(parent: Node, position: Vector3, direction: Vector3, style: NatureVfxStyle, heavy: bool, profile: CombatFeedbackProfile = null, effect_seed: float = 0.0) -> Array[GPUParticles3D]:
	var out: Array[GPUParticles3D] = []
	if parent == null or not parent.is_inside_tree():
		return out
	var aim: Vector3 = direction.normalized() if direction.is_finite() and not direction.is_zero_approx() else Vector3.UP
	for layer: NatureVfxParticleLayer in style.particle_layers:
		if layer == null or layer.count_for(heavy) <= 0:
			continue
		var particles := GPUParticles3D.new()
		particles.name = layer.label if layer.label != "" else "Particles"
		particles.top_level = true
		particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		particles.amount = layer.count_for(heavy)
		particles.lifetime = layer.lifetime
		particles.one_shot = true
		particles.explosiveness = layer.explosiveness
		particles.local_coords = false
		# Covers the whole flight, so the spray is never culled as it leaves the origin.
		var reach: float = layer.reach()
		particles.visibility_aabb = AABB(Vector3.ONE * -reach, Vector3.ONE * reach * 2.0)
		particles.process_material = layer.process_material(aim)
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 2.0)
		var material := particle_material(style, layer, profile, effect_seed + float(out.size()) * 3.7)
		material.render_priority = 11
		quad.material = material
		particles.draw_pass_1 = quad
		parent.add_child(particles)
		particles.global_position = position
		particles.finished.connect(particles.queue_free)
		particles.restart()
		out.append(particles)
	return out


## Adds the scene-bending shockwave under a burst quad. It follows the burst's `progress` through
## set_extra_progress. Returns null when the style has no shockwave.
static func attach_shockwave(burst: MeshInstance3D, style: NatureVfxStyle, heavy: bool) -> MeshInstance3D:
	if burst == null or style.shockwave_strength <= 0.0:
		return null
	var wave := MeshInstance3D.new()
	wave.name = "Shockwave"
	wave.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * style.burst_size_for(heavy) * 2.6
	wave.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = SHOCKWAVE_SHADER
	# Drawn just before the burst. It copies the scene behind it, so drawn after, it would paint
	# the scene back over the burst.
	var burst_material: Material = burst.material_override
	var burst_priority: int = burst_material.render_priority if burst_material != null else 0
	material.render_priority = maxi(burst_priority - 1, RenderingServer.MATERIAL_RENDER_PRIORITY_MIN)
	material.set_shader_parameter("strength", style.shockwave_strength * (1.4 if heavy else 1.0))
	material.set_shader_parameter("speed", style.shockwave_speed)
	material.set_shader_parameter("progress", 0.0)
	wave.material_override = material
	wave.add_to_group(EXTRA_GROUP)
	burst.add_child(wave)
	return wave


## Adds a brief light in the nature's colour under a burst quad, fading over `duration` seconds.
## Returns null when the style has no light.
static func attach_flash_light(burst: MeshInstance3D, style: NatureVfxStyle, heavy: bool, duration: float) -> OmniLight3D:
	if burst == null or style.flash_light_energy <= 0.0 or not burst.is_inside_tree():
		return null
	var light := OmniLight3D.new()
	light.name = "FlashLight"
	light.light_color = style.band_light
	light.light_energy = style.flash_light_energy * (1.4 if heavy else 1.0)
	light.omni_range = style.flash_light_range * (1.25 if heavy else 1.0)
	light.omni_attenuation = 1.6
	light.shadow_enabled = false
	burst.add_child(light)
	var tween: Tween = light.create_tween()
	tween.tween_property(light, "light_energy", 0.0, maxf(duration * 0.6, 0.01)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	return light


## Passes the burst's progress on to the pieces attached under it.
static func set_extra_progress(burst: Node, progress: float) -> void:
	for child: Node in burst.get_children():
		if child.is_in_group(EXTRA_GROUP) and child is MeshInstance3D:
			((child as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("progress", progress)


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
