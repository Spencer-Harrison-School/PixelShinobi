extends GutTest

const CAPSULE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")
const STANDARD: EnemyDef = preload("res://data/enemies/grunt.tres")
const HEAVY: EnemyDef = preload("res://data/enemies/heavy_dummy.tres")
const WIND: TaijutsuStyle = preload("res://data/taijutsu/wind_step.tres")
const PALM: TaijutsuStyle = preload("res://data/taijutsu/gentle_palm.tres")


func _dummy(definition: EnemyDef = STANDARD) -> Grunt:
	var enemy: Grunt = CAPSULE.instantiate() as Grunt
	enemy.definition = definition.duplicate() as EnemyDef
	enemy.definition.max_health = 1000.0
	enemy.set_ai_enabled(false)
	add_child_autofree(enemy)
	return enemy


func _hit(enemy: Grunt, reaction: Hit.Reaction, distance: float = 0.0, source: Node3D = null) -> void:
	var hit: Dictionary = Hit.make(1.0, Vector3.ZERO, [], source)
	hit[Hit.REACTION] = reaction
	hit[Hit.TRANSLATION] = distance
	hit[Hit.DIRECTION] = Vector3.RIGHT
	enemy.take_hit(hit)


func test_weak_hit_states_restart_upgrade_and_recover() -> void:
	var enemy: Grunt = _dummy()
	var attacker := Node3D.new()
	add_child_autofree(attacker)
	attacker.position = Vector3(0, 0, -2)
	_hit(enemy, Hit.Reaction.STUN, 0.0, attacker)
	assert_eq(enemy.state, Grunt.State.HIT_STUN)
	assert_almost_eq(enemy.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.001)
	assert_lt(enemy.visual.scale.y, 1.0, "Reaction pose is applied in take_hit")
	await wait_physics_frames(4)
	assert_gt(enemy._reaction_elapsed, 0.0)
	_hit(enemy, Hit.Reaction.STUN)
	assert_eq(enemy._reaction_elapsed, 0.0, "Weak targets can be stun-locked")
	_hit(enemy, Hit.Reaction.STAGGER)
	assert_eq(enemy.state, Grunt.State.STAGGER)
	_hit(enemy, Hit.Reaction.FLYBACK)
	assert_eq(enemy.state, Grunt.State.FLYBACK)
	_hit(enemy, Hit.Reaction.POP_UP)
	assert_eq(enemy.state, Grunt.State.POP_UP)
	assert_gt(enemy.visual.position.y, 0.0)
	_hit(enemy, Hit.Reaction.STUN)
	assert_eq(enemy.state, Grunt.State.POP_UP)
	_hit(enemy, Hit.Reaction.KNOCKDOWN)
	assert_eq(enemy.state, Grunt.State.KNOCKDOWN)
	await wait_physics_frames(40)
	assert_eq(enemy.state, Grunt.State.APPROACH)
	assert_eq(enemy.visual.scale, Vector3.ONE)
	assert_eq(enemy.visual.rotation, Vector3.ZERO)


func test_elite_and_boss_keep_ai_on_resisted_hits_and_shake() -> void:
	var elite: Grunt = _dummy(HEAVY)
	var boss: Grunt = _dummy()
	boss.definition.reaction_resistance = EnemyDef.ReactionResistance.BOSS
	elite.state = Grunt.State.WINDUP
	boss.state = Grunt.State.WINDUP
	elite._remaining = 1.0
	boss._remaining = 1.0
	var poses: Dictionary = {}
	for enemy: Grunt in [elite, boss]:
		enemy._update_visual()
		poses[enemy] = enemy.visual.transform
	_hit(elite, Hit.Reaction.STUN, 2.0)
	_hit(boss, Hit.Reaction.FLYBACK, 2.0)
	for enemy: Grunt in [elite, boss]:
		assert_eq(enemy.state, Grunt.State.WINDUP)
		assert_eq(enemy._remaining, 1.0)
		assert_eq(enemy.health, 999.0)
		var pose: Transform3D = poses[enemy]
		assert_gt(enemy.visual.position.x, pose.origin.x)
		assert_gt(enemy.visual.position.y, pose.origin.y)
		assert_gt(enemy.visual.rotation.y, pose.basis.get_euler().y)
	_hit(elite, Hit.Reaction.FLYBACK, 3.0)
	assert_eq(elite.state, Grunt.State.STAGGER)
	await wait_physics_frames(4)
	var elapsed: float = elite._reaction_elapsed
	_hit(elite, Hit.Reaction.KNOCKDOWN, 3.0)
	assert_eq(elite.state, Grunt.State.STAGGER)
	assert_eq(elite._reaction_elapsed, elapsed, "Elite stagger cannot be refreshed")
	await wait_physics_frames(24)
	assert_almost_eq(elite.position.x, 1.0, 0.005)
	assert_almost_eq(boss.position.x, 0.0, 0.005)
	_hit(boss, Hit.Reaction.KNOCKDOWN)
	assert_eq(boss.state, Grunt.State.KNOCKDOWN)


func test_signed_translation_scales_with_mass() -> void:
	var enemy: Grunt = _dummy()
	enemy.definition.reaction_mass = 2.0
	_hit(enemy, Hit.Reaction.STAGGER, -0.8)
	await wait_physics_frames(23)
	assert_almost_eq(enemy.position.x, -0.4, 0.005)


func _run_chain(style: TaijutsuStyle) -> void:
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
	player.set_taijutsu_style(style)
	player.aim = Vector3.RIGHT
	player.facing = Vector3.RIGHT
	var enemy: Grunt = _dummy()
	enemy.position.x = 1.25
	var contacts: Array[StringName] = []
	player.confirmed_contact.connect(func(event: Dictionary) -> void:
		var move: TaijutsuMove = event["move"]
		contacts.append(move.id))
	await wait_physics_frames(3)
	for index: int in range(3):
		assert_true(player.trigger_light_attack(), "Start chain move %d" % index)
		for tick: int in range(90):
			await get_tree().physics_frame
			if player.taijutsu.is_cancel_window_open():
				break
		assert_eq(contacts.size(), index + 1, "%s contact on each strike" % style.display_name)
		if contacts.size() != index + 1:
			return
		assert_eq(contacts[index], style.moves[index].id)
	var follow_up: TaijutsuMove = style.moves[0]
	var gap_at_start: Array[float] = [INF]
	player.move_started.connect(func(_move: TaijutsuMove) -> void:
		gap_at_start[0] = absf(enemy.global_position.x - player.global_position.x), CONNECT_ONE_SHOT)
	assert_true(player.trigger_light_attack(), "Swing once more after the finisher")
	var follow_up_was_active: bool = false
	for tick: int in range(55):
		await get_tree().physics_frame
		follow_up_was_active = follow_up_was_active or player.taijutsu.is_active()
	assert_true(follow_up_was_active, "The follow-up reached its active window")
	assert_gt(gap_at_start[0], 2.2, "Flyback clears every limb's pre-T-110 reach")
	# T-110: the follow-up's air pressure carries to a flown-back enemy only within its reach.
	var in_reach: bool = gap_at_start[0] <= follow_up.pressure_reach + 0.3
	assert_eq(contacts.size(), 4 if in_reach else 3, "Follow-up lands only within its pressure reach (gap %.2f)" % gap_at_start[0])


func test_wind_step_chain_keeps_contacts_until_flyback() -> void:
	await _run_chain(WIND)


func test_gentle_palm_chain_keeps_contacts_until_flyback() -> void:
	await _run_chain(PALM)

## Queries the way the player does, with the style's T-065 hitbox_scale.
func test_melee_contacts_allow_a_near_miss_but_keep_a_range_limit() -> void:
	var enemy: Grunt = _dummy()
	var contact: Vector3 = Vector3.UP * 0.75
	for style: TaijutsuStyle in [WIND, PALM]:
		var move: TaijutsuMove = style.moves[0]
		enemy.position.x = 0.62  # T-065 reach: half box * hitbox_scale + body radius, ~0.68-0.71 m
		await wait_physics_frames(2)
		var space: PhysicsDirectSpaceState3D = enemy.get_world_3d().direct_space_state
		assert_has(MeleeHitbox.query_enemies(space, Vector3.ZERO, Vector3.FORWARD, move, [], contact, style.hitbox_scale), enemy)
		enemy.position.x = 0.9
		await wait_physics_frames(2)
		assert_does_not_have(MeleeHitbox.query_enemies(space, Vector3.ZERO, Vector3.FORWARD, move, [], contact, style.hitbox_scale), enemy)
