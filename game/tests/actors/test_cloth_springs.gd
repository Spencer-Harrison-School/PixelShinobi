extends GutTest
## T-031: spring-bone scarf and clamped poncho panels on the Shinobi Mage.

const PLAYER_SCENE: PackedScene = preload("res://actors/player/player.tscn")
const MODEL: PackedScene = preload("res://actors/player/model/shinobi_mage.glb")
const PROFILE: ClothSpringProfile = preload("res://data/cloth/shinobi_cloth_springs.tres")
const TICK: float = 1.0 / 60.0

var model: Node3D
var skeleton: Skeleton3D
var springs: ClothSprings


func before_each() -> void:
	model = MODEL.instantiate() as Node3D
	add_child_autofree(model)
	skeleton = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	springs = ClothSprings.new()
	add_child_autofree(springs)
	springs.bind_model(model)
	# Hold the idle clip still, so the animated target only moves when the test moves the body.
	var anim: AnimationPlayer = model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	anim.play(&"idle")
	anim.pause()


func test_profile_bones_exist_on_the_model() -> void:
	assert_eq(PROFILE.chains.size(), 4, "four scarf pennon chains")
	assert_eq(PROFILE.panels.size(), 4, "four front/back outer robe skirt panels")
	for c: ClothSpringChain in PROFILE.chains:
		assert_true(skeleton.find_bone(c.root_bone) >= 0, "missing %s" % c.root_bone)
		assert_true(skeleton.find_bone(c.end_bone) >= 0, "missing %s" % c.end_bone)
	for p: ClothPanelSpring in PROFILE.panels:
		assert_true(skeleton.find_bone(p.bone) >= 0, "missing %s" % p.bone)
	for col: ClothSpringCollider in PROFILE.colliders:
		assert_true(skeleton.find_bone(col.bone) >= 0, "missing %s" % col.bone)


func test_builds_simulator_and_panels_on_the_physics_clock() -> void:
	var sim: SpringBoneSimulator3D = springs.simulator()
	assert_not_null(sim)
	assert_eq(sim.get_parent(), skeleton)
	assert_eq(sim.setting_count, PROFILE.chains.size())
	assert_eq(sim.get_children().filter(func(n: Node) -> bool: return n is SpringBoneCollisionCapsule3D).size(),
		PROFILE.colliders.size())
	assert_not_null(springs.panel_modifier())
	assert_eq(skeleton.modifier_callback_mode_process, Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS)
	for anim: Node in model.find_children("*", "AnimationMixer", true, false):
		assert_eq((anim as AnimationMixer).callback_mode_process,
			AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS, "clips must share the cloth's clock")


func test_player_scene_binds_cloth_springs() -> void:
	var player := PLAYER_SCENE.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var cs: ClothSprings = player.get_node("ClothSprings") as ClothSprings
	assert_not_null(cs)
	assert_not_null(cs.simulator())
	assert_not_null(cs.panel_modifier())


## Moves the model once per physics tick, like PlayerController, and records the panel angles
## the modifier produced on each tick.
class Mover:
	extends Node
	var target: Node3D
	var panels: ClothPanelModifier
	var velocity: Vector3 = Vector3.ZERO
	var ticks: int = 0
	var angles: Array[PackedFloat32Array] = []

	func _ready() -> void:
		process_physics_priority = -10

	func _physics_process(delta: float) -> void:
		target.global_position += velocity * delta
		ticks += 1
		angles.append(panels.last_angles.duplicate())


func _mover() -> Mover:
	var m := Mover.new()
	m.target = model
	m.panels = springs.panel_modifier()
	add_child_autofree(m)
	return m


func _run_ticks(m: Mover, n: int) -> void:
	var until: int = m.ticks + n
	while m.ticks < until:
		await wait_physics_frames(1)


func test_panels_stay_inside_their_limits_and_front_never_enters_body() -> void:
	var m := _mover()
	m.velocity = (skeleton.global_basis * Vector3(0, 0, 1)).normalized() * 8.0
	await _run_ticks(m, 90)
	m.velocity = Vector3.ZERO
	await _run_ticks(m, 60)
	var min_front := 0.0
	var max_back := 0.0
	var max_front := 0.0
	for row: PackedFloat32Array in m.angles:
		if row.size() < PROFILE.panels.size():
			continue
		for k: int in PROFILE.panels.size():
			var p: ClothPanelSpring = PROFILE.panels[k]
			assert_between(row[k], -p.max_inward_degrees, p.max_outward_degrees)
		min_front = minf(min_front, row[0])
		max_front = maxf(max_front, row[0])
		max_back = maxf(max_back, row[2])
	assert_lt(min_front, 0.0, "front hem trails back against the body while running")
	assert_gt(max_back, 5.0, "back hem flares out while running")
	assert_gt(max_front, 5.0, "front hem swings forward when he stops")
	var pose: Transform3D = skeleton.get_bone_global_pose(skeleton.find_bone(PROFILE.panels[2].bone))
	assert_lt(pose.basis.y.y, 0.0, "back panel still hangs downward")


func test_panels_settle_exactly_to_the_animated_pose() -> void:
	var m := _mover()
	m.velocity = (skeleton.global_basis * Vector3(0, 0, 1)).normalized() * 6.0
	await _run_ticks(m, 30)
	m.velocity = Vector3.ZERO
	await _run_ticks(m, 300)
	for a: float in springs.panel_modifier().last_angles:
		assert_eq(a, 0.0, "asleep: exactly the animated pose, so a still frame renders identically")


func test_teleport_resets_instead_of_whipping() -> void:
	var m := _mover()
	await _run_ticks(m, 2)
	model.global_position += Vector3(PROFILE.teleport_reset_distance * 3.0, 0, 0)
	await _run_ticks(m, 2)
	for row: PackedFloat32Array in m.angles:
		for a: float in row:
			assert_almost_eq(a, 0.0, 0.01, "a teleport restarts the panels from the animated pose")


func test_large_frame_and_time_scale_stay_finite() -> void:
	var pm: ClothPanelModifier = springs.panel_modifier()
	for dt: float in [0.5, 0.0, TICK * 0.1, TICK * 4.0]:
		model.global_position += Vector3(0.3, 0, 0.3)
		pm._process_modification_with_delta(dt)
		for a: float in pm.last_angles:
			assert_false(is_nan(a) or is_inf(a))
