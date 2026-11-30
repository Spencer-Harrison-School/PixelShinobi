extends GutTest
## T-078: the dash's smoke puff and ghost-trail wiring (the GPU passes themselves need a
## RenderingDevice and are checked in the Shader Lab and the arena).
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")

var profile: DashVfxProfile


func _player() -> PlayerController:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	profile = DashVfxProfile.new()
	player.dash_vfx_profile = profile
	add_child_autofree(player)
	return player


func _smoke(player: PlayerController) -> Array[Node]:
	return player.dash_vfx.get_children().filter(func(n: Node) -> bool: return n is GPUParticles3D)


func _overlaid(player: PlayerController) -> bool:
	for mesh: GeometryInstance3D in player.dash_vfx._meshes:
		if mesh.material_overlay != null:
			return true
	return false


func test_dash_puffs_purple_smoke_on_its_first_frame() -> void:
	var player: PlayerController = _player()
	assert_true(player.start_dash())
	var puffs: Array[Node] = _smoke(player)
	assert_eq(puffs.size(), 1, "One puff at the dash origin")
	var puff: GPUParticles3D = puffs[0]
	assert_true(puff.one_shot and puff.emitting)
	assert_eq(puff.amount, profile.smoke_count)
	var mat: ShaderMaterial = (puff.draw_pass_1 as PrimitiveMesh).material as ShaderMaterial
	assert_eq(mat.shader, DashVfx.SMOKE_SHADER, "Uses the ported smoke shader")
	var tint: Color = mat.get_shader_parameter("smoke_color")
	assert_gt(tint.b, tint.g, "Violet")
	assert_gt(tint.r, tint.g, "Violet")
	var age: Gradient = ((puff.process_material as ParticleProcessMaterial).color_ramp as GradientTexture1D).gradient
	assert_lt(age.get_color(0).a, age.get_color(age.get_point_count() - 1).a,
		"Particle alpha climbs with age: it is the dissolve threshold")


func test_smoke_is_thrown_back_from_the_dash() -> void:
	var player: PlayerController = _player()
	player.facing = Vector3.RIGHT
	assert_true(player.start_dash())
	var puff: GPUParticles3D = _smoke(player)[0]
	var dir: Vector3 = (puff.process_material as ParticleProcessMaterial).direction
	assert_almost_eq(dir.x, -1.0, 0.01)


func test_ghost_trail_feeds_only_around_the_dash() -> void:
	var player: PlayerController = _player()
	var vfx: DashVfx = player.dash_vfx
	vfx._process(0.016)
	assert_false(vfx.is_trail_feeding(), "No trail while running or standing")
	assert_false(_overlaid(player))
	assert_true(player.start_dash())
	vfx._process(0.016)
	assert_false(vfx.is_trail_feeding(), "Not on the first frame: it still shows the pose before the dash")
	player._physics_process(1.0 / 60.0)
	vfx._process(0.016)
	assert_true(vfx.is_trail_feeding())
	assert_true(_overlaid(player), "The model writes its stencil while the trail feeds")
	player._physics_process(player.dash_duration + 0.001)
	vfx._process(profile.ghost_tail_time + 0.01)
	assert_false(vfx.is_trail_feeding(), "Feeding stops shortly after the dash")
	vfx._process(2.0)
	assert_false(_overlaid(player), "The stencil overlay comes off once the trail has faded")


func test_trail_rides_the_active_camera_compositor() -> void:
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.make_current()
	var player: PlayerController = _player()
	player.dash_vfx._process(0.016)
	assert_not_null(cam.compositor)
	assert_true(cam.compositor.compositor_effects.has(player.dash_vfx.trail))
	var effect: CompositorEffectGhostTrail = player.dash_vfx.trail
	assert_true(effect.needs_motion_vectors)
	assert_eq(effect.glow_color, profile.trail_color(), "The trail is the smoke's purple")
	player.dash_vfx.queue_free()
	await get_tree().process_frame
	assert_false(cam.compositor.compositor_effects.has(effect), "Removed with the player")


func test_toggles_turn_each_effect_off() -> void:
	var player: PlayerController = _player()
	profile.smoke_enabled = false
	profile.ghost_trail_enabled = false
	assert_true(player.start_dash())
	player.dash_vfx._process(0.016)
	assert_eq(_smoke(player).size(), 0)
	assert_false(_overlaid(player))
	assert_false(player.dash_vfx.trail.enabled)


func test_standing_dash_kicks_up_a_skid_puff() -> void:
	var player: PlayerController = _player()
	profile.skid_puff_delay = 0.0
	assert_true(player.start_dash())
	player._physics_process(player.dash_duration + 0.001)
	assert_true(player.is_sliding())
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(_smoke(player).size(), 2, "Dash puff plus the skid puff")


func test_run_launch_kicks_up_smoke() -> void:
	var player: PlayerController = _player()
	player.heading = Vector3.RIGHT
	player.run_launched.emit()
	var puffs: Array[Node] = _smoke(player)
	assert_eq(puffs.size(), 1)
	assert_eq((puffs[0] as GPUParticles3D).amount, profile.launch_puff_count)
	var dir: Vector3 = ((puffs[0] as GPUParticles3D).process_material as ParticleProcessMaterial).direction
	assert_almost_eq(dir.x, -1.0, 0.01, "Kicked back off the driving foot")
