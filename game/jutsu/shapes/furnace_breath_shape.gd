class_name FurnaceBreathShape
extends JutsuShape
## Fire jutsu: Furnace Breath (T-091, docs/design/01-combat-and-magic.md §7, combat-model.md §5).
## - 3 s continuous flame stream from the front of the character using the CHANNEL state.
## - Player keeps walking while facing turns at a slowed rate; the flame spine bends smoothly
##   with the turn and lights the ground with an OmniLight3D.
## - Leverages the shared volumetric cloud/smoke shader (`render/vfx/dash_smoke.gdshader`) for
##   both a world-space billowing GPUParticles3D flame jet and core 3D cloud plumes along the
##   bending spine so the stream reads as one continuous flow at pixel scale.
## - Ticks at ~10/s (rehit_interval = 0.1 s) as JUTSU-class hits with STUN reactions (stunlocking
##   weak enemies). Combustion's 0.25 s enhancement-hit interval & 0.5 s spread gate pace cascades.
## - Might scales damage; Reach scales length and width. Dash or hit-stun cancels immediately.

signal expired

const CLOUD_SHADER: Shader = preload("res://render/vfx/dash_smoke.gdshader")
const START_SFX: AudioStream = preload("res://audio/jutsu/furnace_breath_start.wav")
const LOOP_SFX: AudioStreamWAV = preload("res://audio/jutsu/furnace_breath_loop.wav")
const END_SFX: AudioStream = preload("res://audio/jutsu/furnace_breath_end.wav")

const SPINE_SEGMENTS := 9

@export var rehit_interval: float = 0.1
@export var stream_width: float = 1.5
@export var spine_bend_rate: float = 10.0

var effective_length: float = 5.2
var effective_width: float = 1.5
var effective_damage: float = 3.5
var duration: float = 3.0
var age: float = 0.0
var cancelled: bool = false
var ticks_fired: int = 0

var _done: bool = false
var _rehit := RehitTracker.new()
var _spine_dirs: Array[Vector3] = []
var _plumes: Array[MeshInstance3D] = []
var _cloud_material: ShaderMaterial
var _flame_particles: GPUParticles3D
var _particle_process: ParticleProcessMaterial
var _ground_light: OmniLight3D
var _audio_oneshot: AudioStreamPlayer3D
var _audio_loop: AudioStreamPlayer3D


func _ready() -> void:
	if cast == null:
		return
	var r_scale: float = cast.range_scale()
	effective_length = maxf(0.8, stats.size * r_scale)
	effective_width = maxf(0.5, stream_width * r_scale)
	effective_damage = cast.scaled_damage(stats.damage)
	duration = cast.jutsu.channel_duration if cast.jutsu != null else maxf(0.1, stats.lifetime)
	_rehit = RehitTracker.new(rehit_interval)

	var init_dir: Vector3 = _caster_facing()
	_spine_dirs.clear()
	for _i: int in range(SPINE_SEGMENTS):
		_spine_dirs.append(init_dir)

	_sync_origin()
	_build_visuals()
	_setup_audio()


func _build_cloud_material(fire_col: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = CLOUD_SHADER

	# Hot yellow-white ignition -> vivid Fire orange body -> deep crimson-ember dissipation.
	var colors := Gradient.new()
	colors.set_color(0, Color(1.0, 0.95, 0.72, 1.0))
	colors.set_color(1, Color(0.55, 0.11, 0.05, 1.0))
	colors.add_point(0.32, fire_col)
	var color_tex := GradientTexture1D.new()
	color_tex.gradient = colors

	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.085
	var noise_tex := NoiseTexture2D.new()
	noise_tex.noise = noise
	noise_tex.seamless = true
	noise_tex.width = 64
	noise_tex.height = 64

	var alpha := Curve.new()
	alpha.add_point(Vector2(0.0, 0.12))
	alpha.add_point(Vector2(0.5, 0.72))
	alpha.add_point(Vector2(1.0, 1.0))
	var alpha_tex := CurveTexture.new()
	alpha_tex.curve = alpha

	mat.set_shader_parameter("smoke_color", Color(1.0, 0.78, 0.45, 0.96))
	mat.set_shader_parameter("color_gradient", color_tex)
	mat.set_shader_parameter("voronoi_noise", noise_tex)
	mat.set_shader_parameter("alpha_curve", alpha_tex)
	mat.set_shader_parameter("fresnel_power", 1.05)
	mat.set_shader_parameter("voronoi_scale", 3.2)
	mat.set_shader_parameter("voronoi_speed", 1.35)
	mat.set_shader_parameter("emission_power", 2.35)
	return mat


func _build_visuals() -> void:
	var fire_col: Color = verbs.effect_color if verbs != null else Color(1.0, 0.48, 0.24, 1.0)
	_cloud_material = _build_cloud_material(fire_col)

	# 1. Core volumetric 3D cloud-shader spheres along the bending spine for instant continuous read.
	var base_sphere := SphereMesh.new()
	base_sphere.radius = 0.5
	base_sphere.height = 1.0
	base_sphere.radial_segments = 10
	base_sphere.rings = 6
	base_sphere.material = _cloud_material
	for i: int in range(SPINE_SEGMENTS):
		var flow_t: float = float(i) / float(maxi(1, SPINE_SEGMENTS - 1))
		var plume := MeshInstance3D.new()
		plume.top_level = true
		plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		plume.mesh = base_sphere
		var s: float = lerpf(effective_width * 0.36, effective_width * 0.85, flow_t)
		plume.scale = Vector3(s, s * 0.82, s)
		add_child(plume)
		_plumes.append(plume)

	# 2. World-space billowing flame cloud GPUParticles3D using the same cloud shader.
	#    Emitted puffs travel along the current facing and bend naturally in world space as you turn.
	var particle_lifetime: float = 0.42
	var jet_speed: float = maxf(4.0, (effective_length * 1.15) / particle_lifetime)
	_particle_process = ParticleProcessMaterial.new()
	_particle_process.direction = _caster_facing()
	_particle_process.spread = 11.0
	_particle_process.flatness = 0.65
	_particle_process.initial_velocity_min = jet_speed * 0.82
	_particle_process.initial_velocity_max = jet_speed * 1.12
	_particle_process.damping_min = 1.6
	_particle_process.damping_max = 2.6
	_particle_process.gravity = Vector3(0.0, 1.4, 0.0)
	_particle_process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	_particle_process.emission_sphere_radius = 0.16
	_particle_process.scale_min = effective_width * 0.38
	_particle_process.scale_max = effective_width * 0.78

	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.35))
	grow.add_point(Vector2(0.4, 1.05))
	grow.add_point(Vector2(1.0, 1.35))
	grow.max_value = 1.5
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	_particle_process.scale_curve = grow_tex

	# Alpha encodes particle age so dash_smoke.gdshader dissolves each fire cloud cleanly.
	var age_grad := Gradient.new()
	age_grad.set_color(0, Color(1, 1, 1, 0.04))
	age_grad.set_color(1, Color(1, 1, 1, 0.98))
	var age_tex := GradientTexture1D.new()
	age_tex.gradient = age_grad
	_particle_process.color_ramp = age_tex

	_flame_particles = GPUParticles3D.new()
	_flame_particles.name = "FurnaceBreathClouds"
	_flame_particles.top_level = true
	_flame_particles.local_coords = false
	_flame_particles.amount = 52
	_flame_particles.lifetime = particle_lifetime
	_flame_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame_particles.process_material = _particle_process
	_flame_particles.draw_pass_1 = base_sphere
	add_child(_flame_particles)
	_flame_particles.emitting = true

	# 3. Dynamic ground fire light that sweeps with the stream.
	_ground_light = OmniLight3D.new()
	_ground_light.top_level = true
	_ground_light.light_color = fire_col
	_ground_light.light_energy = 2.6
	_ground_light.omni_range = maxf(3.5, effective_length * 1.15)
	_ground_light.shadow_enabled = false
	add_child(_ground_light)
	_update_visual_positions()


func _setup_audio() -> void:
	_audio_oneshot = AudioStreamPlayer3D.new()
	_audio_oneshot.top_level = true
	_audio_oneshot.unit_size = 14.0
	add_child(_audio_oneshot)
	_audio_oneshot.global_position = global_position
	_audio_oneshot.stream = START_SFX
	_audio_oneshot.volume_db = -3.0
	_audio_oneshot.play()

	_audio_loop = AudioStreamPlayer3D.new()
	_audio_loop.top_level = true
	_audio_loop.unit_size = 14.0
	add_child(_audio_loop)
	_audio_loop.global_position = global_position
	if LOOP_SFX != null:
		var wav: AudioStreamWAV = LOOP_SFX.duplicate() as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = int(wav.data.size() / 2)
		_audio_loop.stream = wav
	_audio_loop.volume_db = -5.5
	_audio_loop.play()


func _physics_process(delta: float) -> void:
	if _done or cancelled:
		return
	age += delta
	_rehit.advance(delta)
	_sync_origin()
	_step_spine(delta)
	_update_visual_positions()
	_deliver_stream_hits()
	if age >= duration:
		_finish(false)


func cancel_cast() -> void:
	if _done:
		return
	cancelled = true
	_finish(true)


func _finish(was_cancelled: bool) -> void:
	if _done:
		return
	_done = true
	if _flame_particles != null and is_instance_valid(_flame_particles):
		_flame_particles.emitting = false
	if _audio_loop != null and is_instance_valid(_audio_loop):
		_audio_loop.stop()
	if _audio_oneshot != null and is_instance_valid(_audio_oneshot) and is_inside_tree():
		var host: Node = get_parent()
		if host != null and is_instance_valid(host):
			_audio_oneshot.reparent(host, true)
			_audio_oneshot.finished.connect(_audio_oneshot.queue_free, CONNECT_ONE_SHOT)
		_audio_oneshot.global_position = global_position
		_audio_oneshot.stream = END_SFX
		_audio_oneshot.volume_db = -4.0
		_audio_oneshot.play()
	if not was_cancelled and cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"end_channel"):
		cast.caster.call(&"end_channel", self)
	expired.emit()
	queue_free()


func _caster_facing() -> Vector3:
	if cast != null and is_instance_valid(cast.caster):
		var caster_facing: Variant = cast.caster.get(&"facing")
		if caster_facing is Vector3 and not (caster_facing as Vector3).is_zero_approx():
			var flat := Vector3((caster_facing as Vector3).x, 0.0, (caster_facing as Vector3).z)
			if not flat.is_zero_approx():
				return flat.normalized()
	return flat_aim()


func _sync_origin() -> void:
	if cast == null or not is_instance_valid(cast.caster):
		return
	var dir: Vector3 = _caster_facing()
	global_transform = Transform3D(Basis.looking_at(dir, Vector3.UP), cast.caster.global_position)
	if _audio_loop != null and is_instance_valid(_audio_loop):
		_audio_loop.global_position = global_position + dir * (effective_length * 0.4)


func _step_spine(delta: float) -> void:
	if _spine_dirs.is_empty():
		return
	_spine_dirs[0] = _caster_facing()
	var blend: float = clampf(spine_bend_rate * delta, 0.0, 1.0)
	for i: int in range(1, _spine_dirs.size()):
		var prev: Vector3 = _spine_dirs[i - 1]
		var cur: Vector3 = _spine_dirs[i]
		var next_dir: Vector3 = cur.lerp(prev, blend)
		next_dir.y = 0.0
		_spine_dirs[i] = next_dir.normalized() if not next_dir.is_zero_approx() else prev


func _segment_position(index: int) -> Vector3:
	var t: float = float(index) / float(maxi(1, SPINE_SEGMENTS - 1))
	var dist: float = 0.55 + t * maxf(0.1, effective_length - 0.55)
	var dir: Vector3 = _spine_dirs[index] if index < _spine_dirs.size() else _caster_facing()
	return global_position + dir * dist + Vector3.UP * (1.05 - 0.12 * t)


func _update_visual_positions() -> void:
	var dir: Vector3 = _caster_facing()
	var fade: float = 1.0
	if age < 0.12:
		fade = clampf(age / 0.12, 0.2, 1.0)
	elif age > duration - 0.18:
		fade = clampf((duration - age) / 0.18, 0.0, 1.0)
	for i: int in range(_plumes.size()):
		var plume: MeshInstance3D = _plumes[i]
		if is_instance_valid(plume):
			var flow_t: float = float(i) / float(maxi(1, SPINE_SEGMENTS - 1))
			var pulse: float = 0.92 + 0.14 * sin(age * 18.0 - flow_t * 7.0)
			var s: float = lerpf(effective_width * 0.34, effective_width * 0.78, flow_t) * pulse * fade
			plume.global_position = _segment_position(i)
			plume.scale = Vector3(s, s * 0.82, s)
			plume.rotation.y = age * 3.5 + float(i) * 0.7
	if _flame_particles != null and is_instance_valid(_flame_particles):
		_flame_particles.global_position = global_position + dir * 0.55 + Vector3.UP * 1.15
		if _particle_process != null:
			_particle_process.direction = dir
	if _ground_light != null and is_instance_valid(_ground_light):
		var mid_pos: Vector3 = _segment_position(SPINE_SEGMENTS / 2)
		_ground_light.global_position = Vector3(mid_pos.x, global_position.y + 0.9, mid_pos.z)
		_ground_light.light_energy = (2.4 + 0.45 * sin(age * 28.0)) * fade


func _deliver_stream_hits() -> void:
	var enh_rules: EnhancementRules = _caster_enhancement_rules()
	var half_w: float = effective_width * 0.5
	var hit_any: bool = false
	for enemy: Node3D in enemies():
		if not is_instance_valid(enemy) or enemy.is_queued_for_deletion():
			continue
		if not _is_in_stream(enemy.global_position, half_w):
			continue
		if not _rehit.try_hit(enemy.get_instance_id()):
			continue
		hit_any = true
		var dir: Vector3 = _caster_facing()
		var hit: Dictionary = cast.make_hit(
			stats.damage,
			dir * 0.6,
			[],
			enemy.global_position + Vector3.UP * 0.9
		)
		# Stun-class hit reaction so weak enemies caught in the stream are stunlocked.
		hit[Hit.REACTION] = Hit.Reaction.STUN
		if enh_rules != null:
			enh_rules.stamp_hit(hit)
		if enemy.has_method(&"take_hit"):
			enemy.call(&"take_hit", hit)
		if cast != null and is_instance_valid(cast.caster) and cast.caster.has_method(&"deliver_jutsu_feedback"):
			cast.caster.call(&"deliver_jutsu_feedback", enemy, enemy.global_position + Vector3.UP * 0.9, dir, stats.damage, Hit.Reaction.STUN, false)
	if hit_any:
		ticks_fired += 1


func _is_in_stream(world_pos: Vector3, half_width: float) -> bool:
	var radius_sq: float = half_width * half_width
	for i: int in range(_spine_dirs.size()):
		var seg_pos: Vector3 = _segment_position(i)
		var dx: float = world_pos.x - seg_pos.x
		var dz: float = world_pos.z - seg_pos.z
		if dx * dx + dz * dz <= radius_sq:
			return true
	return false


func _caster_enhancement_rules() -> EnhancementRules:
	if cast == null or cast.caster == null or not is_instance_valid(cast.caster):
		return null
	var rules_var: Variant = cast.caster.get(&"enhancement_rules")
	if rules_var is EnhancementRules:
		return rules_var as EnhancementRules
	return null
