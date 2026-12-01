extends GutTest
## T-113: Water Prison spheres use the banded water shader with its noise textures, keep the
## dimmer untrapped sphere and the T-092 hit wobble, and run on the jutsu's own clock. The cast
## rises a water toroid that snaps inward; the snap captures and pops the balls in.

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT_SCENE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const WATER: Nature = preload("res://data/natures/water.tres")

var player: PlayerController


func before_each() -> void:
	player = PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	player.set_nature(WATER)
	add_child_autofree(player)


func _grunt(tier: EnemyDef.ReactionResistance, pos: Vector3) -> Grunt:
	var g: Grunt = GRUNT_SCENE.instantiate() as Grunt
	var def: EnemyDef = (load("res://data/enemies/grunt.tres") as EnemyDef).duplicate()
	def.reaction_resistance = tier
	def.max_health = 500.0
	g.definition = def
	g.ai_enabled = false
	g.add_to_group(&"enemies")
	add_child_autofree(g)
	g.global_position = pos
	return g


func _cast() -> WaterPrisonShape:
	var spawned: Array[Node3D] = []
	player.jutsu_spawner.jutsu_spawned.connect(func(s: Node3D, _c: JutsuCast) -> void: spawned.append(s))
	assert_true(player.cast_jutsu_slot(0))
	return spawned[0] as WaterPrisonShape if not spawned.is_empty() else null


func test_spheres_use_the_banded_water_shader() -> void:
	var weak: Grunt = _grunt(EnemyDef.ReactionResistance.WEAK, Vector3(0.0, 0.0, -3.2))
	var boss: Grunt = _grunt(EnemyDef.ReactionResistance.BOSS, Vector3(0.8, 0.0, -3.2))
	var prison: WaterPrisonShape = _cast()
	assert_not_null(prison)
	prison._physics_process(prison.capture_delay())
	var trapped: ShaderMaterial = prison._spheres[weak.get_instance_id()]["mat"]
	var untrapped: ShaderMaterial = prison._spheres[boss.get_instance_id()]["mat"]
	for mat: ShaderMaterial in [trapped, untrapped]:
		assert_eq(mat.shader.resource_path, "res://render/vfx/water_prison_banded.gdshader")
		assert_true(mat.get_shader_parameter("wave_texture") is NoiseTexture2D)
		assert_true(mat.get_shader_parameter("noise_texture") is NoiseTexture2D)
		assert_almost_eq(float(mat.get_shader_parameter("brightness")), prison.water_brightness, 0.0001)
	assert_almost_eq(float(trapped.get_shader_parameter("alpha_scale")), 1.0, 0.0001)
	assert_almost_eq(float(untrapped.get_shader_parameter("alpha_scale")), prison.untrapped_fade, 0.0001,
		"the boss's untrapped sphere stays dimmer")


func test_noise_textures_tile_seamlessly() -> void:
	for path: String in ["res://render/vfx/water_prison_wave_noise.tres", "res://render/vfx/water_prison_surface_noise.tres"]:
		var tex: NoiseTexture2D = load(path) as NoiseTexture2D
		assert_not_null(tex, path)
		assert_true(tex.seamless, "%s wraps around the sphere without a seam" % path)


func test_hits_wobble_and_the_jutsu_clock_drives_the_water() -> void:
	var weak: Grunt = _grunt(EnemyDef.ReactionResistance.WEAK, Vector3(0.0, 0.0, -3.2))
	var prison: WaterPrisonShape = _cast()
	prison._physics_process(prison.capture_delay())
	var mat: ShaderMaterial = prison._spheres[weak.get_instance_id()]["mat"]
	await wait_physics_frames(20)
	var settled: float = float(mat.get_shader_parameter("wobble"))
	var clock: float = float(mat.get_shader_parameter("time_sec"))
	assert_gt(clock, 0.0, "time_sec follows the prison's age")
	assert_almost_eq(clock, prison.age, 0.05)
	weak.take_hit(Hit.make(5.0, Vector3.ZERO, [], player))
	await wait_physics_frames(1)
	assert_gt(float(mat.get_shader_parameter("wobble")), settled, "a hit jolts the water")


func test_toroid_rises_then_snaps_inward_and_the_snap_captures() -> void:
	var weak: Grunt = _grunt(EnemyDef.ReactionResistance.WEAK, Vector3(0.0, 0.0, -3.2))
	var prison: WaterPrisonShape = _cast()
	prison.set_physics_process(false) # step the clock by hand
	var toroid: MeshInstance3D = prison._toroid
	assert_not_null(toroid, "the cast starts with the water toroid")
	assert_eq((toroid.material_override as ShaderMaterial).shader, prison.sphere_shader, "drawn as the same banded water")
	assert_lt(toroid.position.y, 0.0, "it starts below the ground")
	assert_false(weak.control.is_trapped())
	# Rise: climbs and swells outward (anticipation).
	prison._physics_process(prison.rise_time)
	assert_gt(toroid.position.y, 0.0)
	assert_gt(toroid.scale.x, 1.0, "swells past the trap radius before the snap")
	assert_true(prison._spheres.is_empty(), "no balls yet")
	assert_false(weak.control.is_trapped())
	# Snap: halfway through it is already pulling inward.
	prison._physics_process(prison.snap_time * 0.5)
	assert_lt(toroid.scale.x, 1.0 + prison.toroid_swell)
	assert_false(prison.is_captured())
	# The snap lands: capture, the toroid is gone and the balls start popping in.
	prison._physics_process(prison.snap_time * 0.5 + 0.001)
	assert_true(prison.is_captured())
	assert_true(weak.control.is_trapped())
	assert_almost_eq(weak.control.trap_remaining, prison.prison_duration, 0.05, "the trap counts from the snap")
	assert_false(is_instance_valid(toroid) and not toroid.is_queued_for_deletion(), "the toroid is consumed")
	assert_eq(prison._spheres.size(), 1)


func test_balls_pop_with_an_overshoot_then_settle() -> void:
	var weak: Grunt = _grunt(EnemyDef.ReactionResistance.WEAK, Vector3(0.0, 0.0, -3.2))
	var prison: WaterPrisonShape = _cast()
	prison.set_physics_process(false)
	prison._physics_process(prison.capture_delay())
	var sphere: MeshInstance3D = prison._spheres[weak.get_instance_id()]["sphere"]
	var peak: float = 0.0
	for i: int in 30:
		prison._physics_process(1.0 / 60.0)
		peak = maxf(peak, sphere.scale.x)
	assert_gt(peak, 1.05, "the ball pops past full size")
	assert_almost_eq(prison.pop_ease(1.0), 1.0, 0.0001, "and settles at full size")


func test_zero_rise_and_snap_capture_immediately() -> void:
	var weak: Grunt = _grunt(EnemyDef.ReactionResistance.WEAK, Vector3(0.0, 0.0, -3.2))
	var prison: WaterPrisonShape = _cast()
	prison.set_physics_process(false)
	prison.rise_time = 0.0
	prison.snap_time = 0.0
	assert_eq(prison.capture_delay(), 0.0)
	prison._physics_process(0.0)
	assert_true(prison.is_captured(), "no rise or snap: the prison captures straight away")
	assert_true(weak.control.is_trapped())
