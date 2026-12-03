extends GutTest
## T-110: taijutsu target lock (225-degree facing-centered cone to R, full circle to R/2, nearest wins;
## pure tests here call lock_target without T-120's front weighting, see test_tool_throw_snap.gd),
## doubled reach carried by air pressure, wall obstruction, shared hit identity and the
## air-force effect's extent and timing.

const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const GRUNT: PackedScene = preload("res://actors/enemies/grunt.tscn")
const WIND: TaijutsuStyle = preload("res://data/taijutsu/wind_step.tres")
const PALM: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")
## Pre-T-110 effective reach (meters, enemy center straight ahead, assist off, step included),
## measured with tests/measure_t110_reach.gd on main at 3e13f27.
const BASELINE_REACH: Dictionary = {
	&"light_1": 1.736, &"light_2": 1.738, &"light_3": 2.172,
	&"gp_opening_palm": 1.532, &"gp_piercing_palm": 1.768, &"gp_double_palm": 1.668,
}
const R: float = 4.0


func _lock(targets: Array[Vector3], requested: Vector3 = Vector3.FORWARD, is_clear: Callable = Callable()) -> int:
	return TaijutsuSelector.lock_target(Vector3.ZERO, requested, targets, R, 225.0, 0.5, is_clear)


func _at(degrees: float, distance: float) -> Vector3:
	# Positive degrees turn right of forward (-Z).
	return Vector3.FORWARD.rotated(Vector3.UP, -deg_to_rad(degrees)) * distance


# --- Pure selection ------------------------------------------------------------------------

func test_cone_edges_reach_full_range() -> void:
	assert_eq(_lock([_at(112.4, 3.9)]), 0, "inside the cone near full range")
	assert_eq(_lock([_at(-112.5, 3.0)]), 0, "exactly on the cone edge is eligible")
	assert_eq(_lock([_at(112.6, 3.0)]), -1, "just outside the cone, beyond the inner circle")
	assert_eq(_lock([_at(-112.6, 2.1)]), -1, "outside the cone just past half range")


func test_widened_sector_includes_both_sides_and_rear_quarters() -> void:
	for angle: float in [-112.5, -100.0, -90.0, 90.0, 100.0, 112.5]:
		assert_eq(_lock([_at(angle, R)]), 0, "Eligible at %.1f degrees through full reach" % angle)
	for angle: float in [-112.6, 112.6, -135.0, 135.0, 180.0]:
		assert_eq(_lock([_at(angle, R)]), -1, "Outside sector at %.1f degrees" % angle)


func test_inner_circle_selects_rear_and_side_targets() -> void:
	assert_eq(_lock([_at(180.0, 2.0)]), 0, "directly behind at exactly half range")
	assert_eq(_lock([_at(90.0, 1.2)]), 0, "beside the player inside half range")
	assert_eq(_lock([_at(180.0, 2.01)]), -1, "behind, just past half range")
	assert_eq(_lock([_at(120.0, 2.05)]), -1, "rear quarter just past half range")


func test_exact_maximum_range_and_just_outside() -> void:
	assert_eq(_lock([_at(0.0, R)]), 0)
	assert_eq(_lock([_at(30.0, R)]), 0)
	assert_eq(_lock([_at(0.0, R + 0.01)]), -1)


func test_nearest_eligible_target_wins_over_angle() -> void:
	# A nearer enemy far to the side beats a farther one dead ahead; angle never outranks distance.
	assert_eq(_lock([_at(0.0, 3.0), _at(55.0, 2.5)]), 1)
	# A close enemy behind beats one in front.
	assert_eq(_lock([_at(0.0, 1.6), _at(170.0, 1.0)]), 1)
	# Ineligible targets never win, however near they are to the requested direction.
	assert_eq(_lock([_at(140.0, 2.5), _at(10.0, 3.5)]), 1)


func test_ties_break_deterministically() -> void:
	# Equal distance: the smaller angle from the requested direction wins.
	var requested: Vector3 = _at(5.0, 1.0)
	assert_eq(_lock([_at(-30.0, 2.0), _at(30.0, 2.0)], requested), 1)
	# Equal distance and angle: the lower index wins, whichever order they arrive in.
	assert_eq(_lock([_at(-30.0, 2.0), _at(30.0, 2.0)]), 0)
	assert_eq(_lock([_at(30.0, 2.0), _at(-30.0, 2.0)]), 0)


func test_no_targets_and_invalid_inputs() -> void:
	assert_eq(_lock([]), -1)
	assert_eq(_lock([Vector3.INF]), -1)
	assert_eq(TaijutsuSelector.lock_target(Vector3.ZERO, Vector3.FORWARD, [_at(0.0, 1.0)] as Array[Vector3], 0.0, 225.0, 0.5), -1)
	# A zero requested direction falls back to forward rather than failing.
	assert_eq(_lock([_at(0.0, 3.0)], Vector3.ZERO), 0)


func test_blocked_and_removed_targets_fall_through_to_the_next_nearest() -> void:
	var targets: Array[Vector3] = [_at(0.0, 3.0), _at(20.0, 1.5), _at(-20.0, 2.2)]
	assert_eq(_lock(targets), 1)
	assert_eq(_lock(targets, Vector3.FORWARD, func(i: int) -> bool: return i != 1), 2, "blocked nearest")
	assert_eq(_lock(targets, Vector3.FORWARD, func(i: int) -> bool: return i == 0), 0)
	assert_eq(_lock(targets, Vector3.FORWARD, func(_i: int) -> bool: return false), -1, "all blocked")
	targets.remove_at(1)
	assert_eq(_lock(targets), 1, "removing the locked target re-selects")


func test_pressure_pull_never_chases_far_targets() -> void:
	var move: TaijutsuMove = WIND.moves[0]
	var reach: float = move.strike_reach()
	assert_gt(TaijutsuSelector.pressure_pull(move, reach + 0.1), 0.0, "small step adjust onto a near target")
	assert_eq(TaijutsuSelector.pressure_pull(move, 3.0), 0.0, "the air carries far targets, not a hidden step")
	assert_lt(TaijutsuSelector.pressure_pull(move, 0.2), 0.0, "close targets still shorten the step")


func test_pressure_box_ends_at_the_reach() -> void:
	var move: TaijutsuMove = WIND.moves[0]
	var box: Dictionary = MeleeHitbox.pressure_box(Vector3.ZERO, Vector3.RIGHT, move)
	var xform: Transform3D = box["transform"]
	var size: Vector3 = box["size"]
	assert_almost_eq(xform.origin.x + size.z * 0.5, move.pressure_reach, 0.0001)
	assert_almost_eq(xform.origin.x - size.z * 0.5, move.pressure_start, 0.0001)
	assert_almost_eq(size.x, move.pressure_width, 0.0001)
	var capped: Dictionary = MeleeHitbox.pressure_box(Vector3.ZERO, Vector3.RIGHT, move, 2.0)
	assert_almost_eq((capped["transform"] as Transform3D).origin.x + (capped["size"] as Vector3).z * 0.5, 2.0, 0.0001)
	assert_true(MeleeHitbox.pressure_box(Vector3.ZERO, Vector3.RIGHT, move, 0.1).is_empty(), "a wall at the limb leaves no lane")
	var limb_only := TaijutsuMove.new()
	assert_true(MeleeHitbox.pressure_box(Vector3.ZERO, Vector3.RIGHT, limb_only).is_empty())


func test_both_styles_at_least_double_their_measured_reach() -> void:
	for style: TaijutsuStyle in [WIND, PALM]:
		assert_eq(style.validation_errors(), PackedStringArray())
		assert_almost_eq(style.lock_cone_degrees, 225.0, 0.001)
		assert_almost_eq(style.lock_inner_fraction, 0.5, 0.001)
		for move: TaijutsuMove in style.moves:
			assert_true(move.has_pressure(), "%s carries air pressure" % move.id)
			assert_gte(move.pressure_reach, 2.0 * float(BASELINE_REACH[move.id]), "%s at least doubles" % move.id)
	assert_eq(WIND.moves[0].air_force_shape, 0, "Wind Step kicks sweep")
	assert_eq(PALM.moves[0].air_force_shape, 1, "Gentle Palm strikes burst")


func test_validation_rejects_bad_pressure_data() -> void:
	var style: TaijutsuStyle = WIND.duplicate() as TaijutsuStyle
	var move: TaijutsuMove = WIND.moves[0].duplicate() as TaijutsuMove
	move.pressure_width = 0.0
	style.moves = [move]
	assert_false(style.validation_errors().is_empty())
	move.pressure_width = 1.0
	move.pressure_start = move.pressure_reach
	assert_false(style.validation_errors().is_empty())


func test_tools_keep_limb_only_strikes() -> void:
	for path: String in ["res://data/tools/kunai.tres", "res://data/tools/shuriken.tres",
			"res://data/tools/sword.tres", "res://data/tools/giant_shuriken.tres"]:
		var tool: NinjaToolDef = load(path) as NinjaToolDef
		for move: TaijutsuMove in [tool.link_move, tool.b_move] + tool.link_combo:
			if move != null:
				assert_false(move.has_pressure(), "%s %s stays limb-only" % [path, move.id])


# --- Scene integration ---------------------------------------------------------------------

func _stage(style: TaijutsuStyle, move_index: int = 0) -> PlayerController:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(40, 1, 40)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	add_child_autofree(floor_body)
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	player.collision_mask &= ~MeleeHitbox.ENEMIES_LAYER_MASK
	add_child_autofree(player)
	var library: TaijutsuStyle = style.duplicate() as TaijutsuStyle
	var copy: TaijutsuMove = style.moves[move_index].duplicate() as TaijutsuMove
	copy.entry_stances = [&"neutral"]
	library.moves = [copy]
	player.set_taijutsu_style(library)
	player.facing = Vector3.FORWARD
	player.aim_assist_strength = 1.0
	return player


func _grunt(at: Vector3) -> Grunt:
	var grunt: Grunt = GRUNT.instantiate() as Grunt
	grunt.definition = (load("res://data/enemies/grunt.tres") as EnemyDef).duplicate() as EnemyDef
	grunt.definition.max_health = 1000.0
	grunt.set_ai_enabled(false)
	add_child_autofree(grunt)
	grunt.global_position = at
	grunt.set_physics_process(false)
	return grunt


func _wall(center: Vector3, size: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	wall.add_child(shape)
	wall.position = center
	add_child_autofree(wall)


## Plays one strike to its end; returns contacts per target instance id.
func _strike(player: PlayerController) -> Dictionary:
	var contacts: Dictionary = {}
	var on_contact: Callable = func(event: Dictionary) -> void:
		var id: int = (event["target"] as Node).get_instance_id()
		contacts[id] = int(contacts.get(id, 0)) + 1
	player.confirmed_contact.connect(on_contact)
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack(), "strike starts")
	for tick: int in 70:
		await get_tree().physics_frame
		if player.state != PlayerController.State.ATTACK:
			break
	player.confirmed_contact.disconnect(on_contact)
	return contacts


func test_every_move_hits_at_its_new_maximum_range_and_not_beyond() -> void:
	for style: TaijutsuStyle in [WIND, PALM]:
		for index: int in style.moves.size():
			var move: TaijutsuMove = style.moves[index]
			for case: Array in [[move.pressure_reach, 1], [move.pressure_reach + 0.45, 0]]:
				var player: PlayerController = _stage(style, index)
				var grunt: Grunt = _grunt(Vector3(0.0, 0.0, -float(case[0])))
				var contacts: Dictionary = await _strike(player)
				assert_eq(int(contacts.get(grunt.get_instance_id(), 0)), int(case[1]),
					"%s at %.2f m" % [move.id, case[0]])
				if int(case[1]) == 1:
					assert_almost_eq(grunt.health, 1000.0 - move.damage, 0.001, "%s deals its damage once" % move.id)
				player.free()
				grunt.free()


func test_limb_and_air_overlap_never_double_hit() -> void:
	for style: TaijutsuStyle in [WIND, PALM]:
		var player: PlayerController = _stage(style, 0)
		var grunt: Grunt = _grunt(Vector3(0.0, 0.0, -1.0))
		var contacts: Dictionary = await _strike(player)
		assert_eq(int(contacts.get(grunt.get_instance_id(), 0)), 1, "%s: one direct hit" % style.id)
		assert_almost_eq(grunt.health, 1000.0 - style.moves[0].damage, 0.001)
		player.free()
		grunt.free()


func test_rear_target_inside_half_range_turns_the_player_and_lands() -> void:
	var player: PlayerController = _stage(WIND, 0)
	var grunt: Grunt = _grunt(Vector3(0.6, 0.0, 1.4))  # behind and to the right, ~1.52 m < 1.75 m
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	var to_grunt: Vector3 = Vector3(0.6, 0.0, 1.4).normalized()
	assert_almost_eq(player._strike_aim.angle_to(to_grunt), 0.0, 0.001, "faces the locked enemy at start")
	assert_almost_eq(player.facing.angle_to(to_grunt), 0.0, 0.001)
	assert_almost_eq(player.visual.rotation.y, atan2(to_grunt.x, to_grunt.z), 0.001)
	assert_eq(player._lock_target, grunt)
	var hit: Array[bool] = [false]
	player.confirmed_contact.connect(func(_e: Dictionary) -> void: hit[0] = true)
	for tick: int in 60:
		await get_tree().physics_frame
	assert_true(hit[0], "the turned strike connects")


func test_cone_edge_target_at_full_range_is_locked_and_hit() -> void:
	var player: PlayerController = _stage(WIND, 0)
	var reach: float = WIND.moves[0].pressure_reach
	var at: Vector3 = _at(-112.5, reach)
	var grunt: Grunt = _grunt(at)
	var contacts: Dictionary = await _strike(player)
	assert_eq(player._lock_target, grunt)
	assert_eq(int(contacts.get(grunt.get_instance_id(), 0)), 1)


func test_palm_snaps_to_the_other_widened_edge_and_hits() -> void:
	var player: PlayerController = _stage(PALM, 0)
	var grunt: Grunt = _grunt(_at(112.5, PALM.moves[0].pressure_reach))
	var contacts: Dictionary = await _strike(player)
	assert_eq(player._lock_target, grunt)
	assert_eq(int(contacts.get(grunt.get_instance_id(), 0)), 1)


func test_nearest_enemy_is_chosen_and_each_chain_move_relocks() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	player.collision_mask &= ~MeleeHitbox.ENEMIES_LAYER_MASK
	add_child_autofree(player)
	player.set_taijutsu_style(WIND)
	player.facing = Vector3.FORWARD
	var far: Grunt = _grunt(Vector3(0.0, 0.0, -3.0))
	# T-120: both are in the 90-degree front priority cone; 2.2 m at 30 deg scores
	# 2.2 * (1 + 30/180) = 2.57 and beats 3.0 m straight ahead.
	var near: Grunt = _grunt(_at(30.0, 2.2))
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	assert_eq(player._lock_target, near, "nearer front enemy wins over the one straight ahead")
	near.global_position = Vector3(30, 0, 30)  # gone before the next press
	for tick: int in 40:
		await get_tree().physics_frame
		if player.taijutsu.is_cancel_window_open():
			break
	assert_true(player.trigger_light_attack())
	await wait_physics_frames(1)
	assert_eq(player._lock_target, far, "the next chain move chooses again")


func test_dead_and_untargetable_enemies_are_never_locked() -> void:
	var player: PlayerController = _stage(WIND, 0)
	var dead: Grunt = _grunt(Vector3(0.0, 0.0, -1.0))
	dead.state = Grunt.State.DEAD
	var off_layer: Grunt = _grunt(Vector3(0.0, 0.0, -1.5))
	off_layer.collision_layer = 0
	var live: Grunt = _grunt(Vector3(0.0, 0.0, -2.5))
	await wait_physics_frames(2)
	assert_false(PlayerController.is_lockable(dead))
	assert_false(PlayerController.is_lockable(off_layer))
	assert_true(PlayerController.is_lockable(live))
	assert_true(player.trigger_light_attack())
	assert_eq(player._lock_target, live)


func test_walls_block_the_lock_and_the_air() -> void:
	var player: PlayerController = _stage(WIND, 0)
	_wall(Vector3(0.0, 1.0, -1.6), Vector3(4.0, 3.0, 0.3))
	var grunt: Grunt = _grunt(Vector3(0.4, 0.0, -2.6))
	var contacts: Dictionary = await _strike(player)
	assert_null(player._lock_target, "no lock through the wall")
	assert_lt(player._strike_reach, 1.6, "the air stops at the wall")
	assert_eq(int(contacts.get(grunt.get_instance_id(), 0)), 0, "no pressure hit through the wall")


func test_assist_off_attacks_the_requested_direction_with_full_reach() -> void:
	var player: PlayerController = _stage(PALM, 0)
	player.aim_assist_enabled = false
	var side: Grunt = _grunt(Vector3(1.0, 0.0, 0.0))
	var ahead: Grunt = _grunt(Vector3(0.0, 0.0, -PALM.moves[0].pressure_reach))
	var contacts: Dictionary = await _strike(player)
	assert_null(player._lock_target)
	assert_almost_eq(player._strike_aim.angle_to(Vector3.FORWARD), 0.0, 0.0001)
	assert_eq(int(contacts.get(ahead.get_instance_id(), 0)), 1, "reach does not depend on assist")
	assert_eq(int(contacts.get(side.get_instance_id(), 0)), 0)


func test_attack_speed_keeps_the_reach() -> void:
	var player: PlayerController = _stage(WIND, 2)
	player.set_attack_speed_multiplier(1.6)
	var grunt: Grunt = _grunt(Vector3(0.0, 0.0, -WIND.moves[2].pressure_reach))
	var contacts: Dictionary = await _strike(player)
	assert_eq(int(contacts.get(grunt.get_instance_id(), 0)), 1)


# --- Air-force effect ----------------------------------------------------------------------

func test_air_force_shows_the_real_reach_even_on_a_miss() -> void:
	var player: PlayerController = _stage(PALM, 1)
	var move: TaijutsuMove = player.taijutsu_style.moves[0]
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	var vfx: TaijutsuAirForceVfx = player.air_force_vfx
	assert_false(vfx.is_playing(), "nothing during startup")
	for tick: int in 40:
		await get_tree().physics_frame
		if player.taijutsu.is_active():
			break
	assert_true(vfx.is_playing(), "the air launches at contact")
	var expected_end: Vector3 = player._strike_origin + Vector3.FORWARD * move.pressure_reach
	assert_almost_eq(Vector2(vfx.reach_endpoint.x, vfx.reach_endpoint.z), Vector2(expected_end.x, expected_end.z), Vector2.ONE * 0.001)
	assert_almost_eq(vfx.lane_width, move.pressure_width, 0.0001)
	var limb: Vector3 = player.animator.strike_position(move.striking_bone)
	assert_lt(Vector2(vfx.limb_origin.x - limb.x, vfx.limb_origin.z - limb.z).length(), 0.35, "starts at the striking limb")
	var lifetime: float = move.air_force_travel + move.air_force_linger
	await wait_seconds(lifetime / player.effective_attack_playback_rate() + 0.15)
	assert_false(vfx.is_playing(), "restrained persistence: gone after travel + linger")


func test_air_force_cancels_cleanly_and_never_owns_damage() -> void:
	var player: PlayerController = _stage(WIND, 0)
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	for tick: int in 40:
		await get_tree().physics_frame
		if player.taijutsu.is_active():
			break
	assert_true(player.air_force_vfx.is_playing())
	var grunt: Grunt = _grunt(Vector3(0.0, 0.0, -2.0))
	player.take_hit(Hit.make(1.0, Vector3.ZERO, [], grunt))
	assert_ne(player.state, PlayerController.State.ATTACK)
	await wait_physics_frames(6)
	assert_false(player.air_force_vfx.is_playing(), "an interrupted strike's air fades at once")
	assert_eq(grunt.health, 1000.0, "the effect never deals damage")


func test_far_hits_land_when_the_air_arrives() -> void:
	var times: Array[float] = []
	for distance: float in [1.0, WIND.moves[0].pressure_reach]:
		var player: PlayerController = _stage(WIND, 0)
		var grunt: Grunt = _grunt(Vector3(0.0, 0.0, -distance))
		var at: Array[float] = [-1.0]
		player.confirmed_contact.connect(func(_e: Dictionary) -> void: at[0] = player.taijutsu.move_elapsed)
		await _strike(player)
		assert_gt(at[0], 0.0, "hit at %.2f m" % distance)
		times.append(at[0])
		player.free()
		grunt.free()
	var move: TaijutsuMove = WIND.moves[0]
	assert_gt(times[1], times[0], "the far enemy is hit after the near one")
	assert_lte(times[1], move.startup + move.air_force_travel + 0.02, "and no later than the front's travel")


func test_tool_moves_between_light_inputs_stay_limb_only() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	player.set_taijutsu_style(WIND)
	player.set_ninja_tool(&"sword")
	player.facing = Vector3.FORWARD
	await wait_physics_frames(2)
	assert_true(player.trigger_light_attack())
	assert_gt(player._strike_reach, 0.0)
	for tick: int in 40:
		await get_tree().physics_frame
		if player.taijutsu.is_cancel_window_open():
			break
	assert_true(player.trigger_tool_link())
	await wait_physics_frames(1)
	assert_false(player.taijutsu.current_move.has_pressure(), "the tool strike has no air lane")
	assert_eq(player._strike_reach, 0.0)
	for tick: int in 40:
		await get_tree().physics_frame
		assert_false(player._pressure_live, "no pressure query during a tool move")
		if player.state != PlayerController.State.ATTACK or player.taijutsu.is_cancel_window_open():
			break
	assert_true(player.trigger_light_attack(), "the light chain resumes after the tool")
	assert_true(player.taijutsu.current_move.has_pressure())
