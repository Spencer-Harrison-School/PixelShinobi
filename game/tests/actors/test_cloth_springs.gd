extends GutTest
## T-069: soft bone-chain cloth (coat panels and scarf pennons) on the Ronin.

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
	assert_eq(PROFILE.chains.size(), 19, "8 over-robe and 7 under-robe panels, 4 pennons")
	for c: ClothSpringChain in PROFILE.chains:
		assert_gt(skeleton.find_bone(c.root_bone), -1, c.root_bone)
		assert_gt(skeleton.find_bone(c.end_bone), -1, c.end_bone)
	for col: ClothSpringCollider in PROFILE.colliders:
		assert_gt(skeleton.find_bone(col.bone), -1, col.bone)


func test_builds_one_chain_modifier_on_the_physics_clock() -> void:
	assert_eq(skeleton.modifier_callback_mode_process, Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_PHYSICS)
	var m: ClothChainModifier = springs.chain_modifier()
	assert_not_null(m)
	assert_eq(m.get_parent(), skeleton)
	await wait_physics_frames(2)
	assert_eq(m.chain_points(&"over_robe_01").size(), 6, "five bone heads and the hem")
	assert_gt(m._links.size(), 6, "skirt panels are linked to their neighbours")


func test_player_scene_binds_cloth_springs() -> void:
	var player: Node = PLAYER_SCENE.instantiate()
	add_child_autofree(player)
	var cs: ClothSprings = player.get_node("ClothSprings") as ClothSprings
	assert_not_null(cs)
	assert_not_null(cs.chain_modifier())


## Moves and turns the model once per physics tick, like PlayerController.
class Mover:
	extends Node
	var target: Node3D
	var velocity: Vector3 = Vector3.ZERO
	var turn_rate: float = 0.0
	var ticks: int = 0

	func _ready() -> void:
		process_physics_priority = -10

	func _physics_process(delta: float) -> void:
		target.global_position += velocity * delta
		target.rotate_y(turn_rate * delta)
		ticks += 1


func _mover() -> Mover:
	var m := Mover.new()
	m.target = model
	add_child_autofree(m)
	return m


func _run_ticks(m: Mover, n: int) -> void:
	var until: int = m.ticks + n
	while m.ticks < until:
		await wait_physics_frames(1)


## Average of (hem - animated hem) along `dir` over the given chains.
func _hem_lag(ids: Array[StringName], dir: Vector3) -> float:
	var cm: ClothChainModifier = springs.chain_modifier()
	var total: float = 0.0
	for id: StringName in ids:
		var p: PackedVector3Array = cm.chain_points(id)
		var t: PackedVector3Array = cm.chain_targets(id)
		total += (p[p.size() - 1] - t[t.size() - 1]).dot(dir)
	return total / ids.size()


func test_running_the_cloth_trails_and_streams_back() -> void:
	var m := _mover()
	var forward: Vector3 = (skeleton.global_basis * Vector3(0, 0, 1)).normalized()
	m.velocity = forward * 6.0
	await _run_ticks(m, 60)
	var pennons: Array[StringName] = [&"ash_pennon", &"sable_pennon", &"madder_pennon", &"smoke_pennon"]
	var back: Array[StringName] = [&"over_robe_05", &"over_robe_06", &"over_robe_07", &"over_robe_08"]
	assert_lt(_hem_lag(pennons, forward), -0.15, "scarf pennons stream back behind the run")
	assert_lt(_hem_lag(back, forward), -0.08, "the coat's back panels flare back")


func test_turning_swings_the_cloth_out_then_it_comes_round_behind() -> void:
	var m := _mover()
	m.velocity = (skeleton.global_basis * Vector3(0, 0, 1)).normalized() * 6.0
	await _run_ticks(m, 40)
	m.turn_rate = PI / 0.3   # 180 degrees in 0.3 s
	m.velocity = Vector3.ZERO
	var peak: float = 0.0
	for _i: int in 18:
		await _run_ticks(m, 1)
		for d: float in springs.chain_modifier().last_deflections:
			peak = maxf(peak, d)
	assert_gt(peak, 25.0, "a fast turn swings the cloth well out of its animated pose")
	m.turn_rate = 0.0


func test_cloth_never_enters_the_body() -> void:
	var m := _mover()
	var cm: ClothChainModifier = springs.chain_modifier()
	var forward: Vector3 = (skeleton.global_basis * Vector3(0, 0, 1)).normalized()
	var worst: float = 0.0
	for phase: Array in [[forward * 6.0, 0.0, 40], [Vector3.ZERO, PI / 0.3, 18], [-forward * 6.0, 0.0, 30], [Vector3.ZERO, 0.0, 60]]:
		m.velocity = phase[0]
		m.turn_rate = phase[1]
		for _i: int in int(phase[2]):
			await _run_ticks(m, 1)
			var caps: Array = cm._capsules(skeleton, skeleton.global_transform)
			for c: ClothSpringChain in PROFILE.chains:
				var pts: PackedVector3Array = cm.chain_points(c.id)
				for k: int in range(1, pts.size()):
					for cap: Array in caps:
						var inside: Vector3 = ClothChainModifier._push_out(pts[k], cap[0], cap[1], float(cap[2]))
						worst = maxf(worst, inside.distance_to(pts[k]))
	assert_lt(worst, 0.02, "cloth points stay out of the body capsules (worst %.1f cm)" % (worst * 100.0))


func test_cloth_settles_and_freezes_so_still_frames_are_identical() -> void:
	var m := _mover()
	m.velocity = (skeleton.global_basis * Vector3(0, 0, 1)).normalized() * 6.0
	await _run_ticks(m, 30)
	m.velocity = Vector3.ZERO
	await _run_ticks(m, 400)
	var cm: ClothChainModifier = springs.chain_modifier()
	for c: ClothSpringChain in PROFILE.chains:
		assert_true(cm.is_chain_asleep(c.id), "%s settles and sleeps" % c.id)
	var before: Array[Transform3D] = []
	var bones: Array[int] = []
	for c: ClothSpringChain in PROFILE.chains:
		bones.append(skeleton.find_bone(c.end_bone))
	for b: int in bones:
		before.append(skeleton.get_bone_global_pose(b))
	await _run_ticks(m, 3)
	for i: int in bones.size():
		assert_eq(skeleton.get_bone_global_pose(bones[i]), before[i], "a still body renders the same cloth every frame")


func test_teleport_resets_instead_of_whipping() -> void:
	var m := _mover()
	await _run_ticks(m, 2)
	model.global_position += Vector3(PROFILE.teleport_reset_distance * 3.0, 0, 0)
	await _run_ticks(m, 2)
	for d: float in springs.chain_modifier().last_deflections:
		assert_lt(d, 1.0, "a teleport restarts the cloth from the animated pose")


func test_large_frame_and_zero_frame_stay_finite() -> void:
	var cm: ClothChainModifier = springs.chain_modifier()
	await wait_physics_frames(1)
	for dt: float in [0.5, 0.0, TICK * 0.1, TICK * 4.0]:
		model.global_position += Vector3(0.3, 0, 0.3)
		cm._process_modification_with_delta(dt)
		for c: ClothSpringChain in PROFILE.chains:
			for p: Vector3 in cm.chain_points(c.id):
				assert_true(p.is_finite())


func test_cost_per_frame_is_small() -> void:
	var cm: ClothChainModifier = springs.chain_modifier()
	await wait_physics_frames(1)
	var forward: Vector3 = (skeleton.global_basis * Vector3(0, 0, 1)).normalized()
	var start: int = Time.get_ticks_usec()
	for _i: int in 60:
		model.global_position += forward * 0.1
		cm._process_modification_with_delta(TICK)
	var ms: float = float(Time.get_ticks_usec() - start) / 60.0 / 1000.0
	gut.p("ClothChainModifier: %.3f ms per frame, all chains awake" % ms)
	assert_lt(ms, 0.8, "cloth costs %.2f ms a frame (debug build; release is faster)" % ms)
