class_name DashVfx
extends Node3D
## T-078: the dash's visual effects, owned by the PlayerController.
## - A burst of purple smoke at the dash origin on the dash's first frame (dash_smoke.gdshader:
##   the particle's age dissolves it through noise with a hard edge), and a smaller puff where the
##   skid stop digs in.
## - The ghost trail: while the player dashes, its model draws a stencil reference through an
##   invisible overlay material, and CompositorEffectGhostTrail (attached to the active camera)
##   stamps those pixels into a reprojected history of violet afterimages.
## Every number lives in the DashVfxProfile.

## Must match CompositorEffectGhostTrail.STENCIL_REFERENCE.
const STENCIL_REFERENCE: int = 0x5A
const SMOKE_SHADER: Shader = preload("res://render/vfx/dash_smoke.gdshader")

var profile: DashVfxProfile
var trail: CompositorEffectGhostTrail = CompositorEffectGhostTrail.new()
var _player: PlayerController
var _model: Node3D
var _meshes: Array[GeometryInstance3D] = []
var _stencil_overlay: StandardMaterial3D
var _smoke_material: ShaderMaterial
var _camera: Camera3D
var _feed_timer: float = 0.0
var _overlay_timer: float = 0.0
var _trail_was_enabled: bool = true


func setup(player: PlayerController, model: Node3D, vfx_profile: DashVfxProfile) -> void:
	_player = player
	_model = model
	profile = vfx_profile if vfx_profile != null else DashVfxProfile.new()
	_meshes.clear()
	_collect_meshes(model)
	_stencil_overlay = StandardMaterial3D.new()
	_stencil_overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_stencil_overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_stencil_overlay.albedo_color = Color(0, 0, 0, 0)
	_stencil_overlay.stencil_mode = BaseMaterial3D.STENCIL_MODE_CUSTOM
	_stencil_overlay.stencil_flags = BaseMaterial3D.STENCIL_FLAG_WRITE
	_stencil_overlay.stencil_compare = BaseMaterial3D.STENCIL_COMPARE_ALWAYS
	_stencil_overlay.stencil_reference = STENCIL_REFERENCE
	player.dash_started.connect(_on_dash_started)
	player.dash_finished.connect(_on_dash_finished)
	player.skid_started.connect(_on_skid_started)
	player.run_launched.connect(_on_run_launched)


func _exit_tree() -> void:
	_detach_trail()


func _process(delta: float) -> void:
	_sync_trail()
	if _feed_timer > 0.0:
		_feed_timer = maxf(0.0, _feed_timer - delta)
	# The first dash frame still shows the pose before the dash; start stamping one frame in.
	var dashing: bool = _player != null and _player.is_dashing and _player._dash_elapsed > 0.012
	trail.feed = 1.0 if dashing or _feed_timer > 0.0 else 0.0
	if _overlay_timer > 0.0:
		_overlay_timer -= delta
		if _overlay_timer <= 0.0 and trail.feed <= 0.0:
			_set_overlay(false)


func is_trail_feeding() -> bool:
	return trail.feed > 0.0


func _on_dash_started() -> void:
	if profile.smoke_enabled:
		var back: Vector3 = -_dash_direction()
		spawn_smoke(_player.global_position + back * 0.15, back, profile.smoke_count, 1.0)
	if profile.ghost_trail_enabled:
		_set_overlay(true)
		_overlay_timer = _trail_fade_time()


func _on_dash_finished() -> void:
	_feed_timer = profile.ghost_tail_time
	_overlay_timer = profile.ghost_tail_time + _trail_fade_time()


## One puff of `count` smoke balls at `origin`, thrown along `direction` (flattened to the floor).
func spawn_smoke(origin: Vector3, direction: Vector3, count: int, scale_mult: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "DashSmoke"
	particles.top_level = true
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.amount = maxi(1, count)
	particles.lifetime = profile.smoke_lifetime
	particles.local_coords = false
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	particles.process_material = _process_material(direction, scale_mult)
	particles.draw_pass_1 = _smoke_mesh()
	add_child(particles)
	particles.global_position = origin
	particles.emitting = true
	particles.finished.connect(particles.queue_free)
	return particles


func _process_material(direction: Vector3, scale_mult: float) -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	var flat := Vector3(direction.x, 0.0, direction.z)
	m.direction = flat.normalized() if not flat.is_zero_approx() else Vector3.BACK
	m.spread = profile.smoke_spread_degrees
	m.flatness = 0.7
	m.initial_velocity_min = profile.smoke_speed * 0.45
	m.initial_velocity_max = profile.smoke_speed
	m.damping_min = profile.smoke_damping * 0.8
	m.damping_max = profile.smoke_damping
	m.gravity = Vector3(0.0, profile.smoke_rise, 0.0)
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(0.25, 0.08, 0.25)
	m.scale_min = profile.smoke_size.x * 2.0 * scale_mult
	m.scale_max = profile.smoke_size.y * 2.0 * scale_mult
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 1.0 / maxf(profile.smoke_growth, 0.01)))
	grow.add_point(Vector2(0.35, 0.9))
	grow.add_point(Vector2(1.0, 1.0))
	grow.max_value = maxf(1.0, 1.0 / maxf(profile.smoke_growth, 0.01))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	m.scale_curve = grow_tex
	m.angle_min = -180.0
	m.angle_max = 180.0
	# The particle's alpha is its age: the shader dissolves the puff as it climbs to 1.
	var age := Gradient.new()
	age.set_color(0, Color(1, 1, 1, 0.02))
	age.set_color(1, Color(1, 1, 1, 1.0))
	var age_tex := GradientTexture1D.new()
	age_tex.gradient = age
	m.color_ramp = age_tex
	return m


func _smoke_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.5
	mesh.height = 1.0
	mesh.radial_segments = 10
	mesh.rings = 5
	mesh.material = smoke_material()
	return mesh


func smoke_material() -> ShaderMaterial:
	var feedback: CombatFeedbackProfile = _player.feedback_profile if _player != null else preload("res://render/default_combat_feedback_profile.tres")
	if _smoke_material != null:
		feedback.apply_ink_style(_smoke_material)
		return _smoke_material
	_smoke_material = ShaderMaterial.new()
	_smoke_material.shader = SMOKE_SHADER
	feedback.apply_ink_style(_smoke_material)
	var colors := Gradient.new()
	colors.set_color(0, profile.smoke_birth_color)
	colors.set_color(1, profile.smoke_death_color)
	colors.add_point(0.35, profile.smoke_mid_color)
	var color_tex := GradientTexture1D.new()
	color_tex.gradient = colors
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_CELLULAR
	noise.frequency = 0.08
	var noise_tex := NoiseTexture2D.new()
	noise_tex.noise = noise
	noise_tex.seamless = true
	noise_tex.width = 64
	noise_tex.height = 64
	var alpha := Curve.new()
	alpha.add_point(Vector2(0.0, 0.1))
	alpha.add_point(Vector2(0.5, 0.65))
	alpha.add_point(Vector2(1.0, 1.0))
	var alpha_tex := CurveTexture.new()
	alpha_tex.curve = alpha
	_smoke_material.set_shader_parameter("smoke_color", profile.smoke_color)
	_smoke_material.set_shader_parameter("color_gradient", color_tex)
	_smoke_material.set_shader_parameter("voronoi_noise", noise_tex)
	_smoke_material.set_shader_parameter("alpha_curve", alpha_tex)
	_smoke_material.set_shader_parameter("fresnel_power", profile.smoke_fresnel_power)
	_smoke_material.set_shader_parameter("voronoi_scale", profile.smoke_noise_scale)
	_smoke_material.set_shader_parameter("voronoi_speed", profile.smoke_noise_speed)
	_smoke_material.set_shader_parameter("emission_power", profile.smoke_emission)
	return _smoke_material


func _dash_direction() -> Vector3:
	var d: Vector3 = _player._dash_direction if _player != null else Vector3.ZERO
	return d.normalized() if not d.is_zero_approx() else Vector3.FORWARD


func _trail_fade_time() -> float:
	# Frames until the history falls below one alpha band.
	var length: float = clampf(profile.ghost_length, 0.01, 0.99)
	return clampf(log(0.05) / log(length) / 60.0, 0.05, 2.0)


func _set_overlay(on: bool) -> void:
	for mesh: GeometryInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.material_overlay = _stencil_overlay if on else null


func _collect_meshes(node: Node) -> void:
	if node is GeometryInstance3D and not (node is GPUParticles3D):
		_meshes.append(node as GeometryInstance3D)
	for child: Node in node.get_children():
		_collect_meshes(child)


## Keep the trail on the active camera's compositor and in step with the profile.
func _sync_trail() -> void:
	trail.gain = profile.ghost_gain
	trail.length = profile.ghost_length
	trail.glow_color = profile.trail_color()
	trail.enabled = profile.ghost_trail_enabled
	if profile.ghost_trail_enabled and not _trail_was_enabled:
		trail.reset_history()
	if not profile.ghost_trail_enabled:
		_set_overlay(false)
	_trail_was_enabled = profile.ghost_trail_enabled
	var cam: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == _camera:
		return
	_detach_trail()
	_camera = cam
	if _camera == null:
		return
	if _camera.compositor == null:
		_camera.compositor = Compositor.new()
	var effects: Array[CompositorEffect] = _camera.compositor.compositor_effects
	if not effects.has(trail):
		effects.append(trail)
		_camera.compositor.compositor_effects = effects
	trail.reset_history()


func _detach_trail() -> void:
	if _camera != null and is_instance_valid(_camera) and _camera.compositor != null:
		var effects: Array[CompositorEffect] = _camera.compositor.compositor_effects
		effects.erase(trail)
		_camera.compositor.compositor_effects = effects
	_camera = null


## A skid stop (after a standing dash or a run) kicks up purple smoke where the lead heel digs in.
func _on_skid_started(_from_dash: bool) -> void:
	if not profile.smoke_enabled or profile.skid_puff_count <= 0:
		return
	var forward: Vector3 = _player._slide_direction
	if profile.skid_puff_delay <= 0.0:
		_skid_puff(forward)
		return
	get_tree().create_timer(profile.skid_puff_delay, false).timeout.connect(func() -> void: _skid_puff(forward))


func _skid_puff(forward: Vector3) -> void:
	if is_instance_valid(_player):
		spawn_smoke(_player.global_position + forward * 0.55, forward, profile.skid_puff_count, 0.6)


## The run launch kicks smoke back off the driving foot.
func _on_run_launched() -> void:
	if not profile.smoke_enabled or profile.launch_puff_count <= 0:
		return
	var back: Vector3 = -_player.heading.normalized() if not _player.heading.is_zero_approx() else -_player.facing
	spawn_smoke(_player.global_position + back * 0.3, back, profile.launch_puff_count, profile.launch_puff_scale)
