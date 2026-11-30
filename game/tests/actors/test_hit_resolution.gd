extends GutTest
## T-081: enemies resolve hits in the combat-model order (docs/tech/combat-model.md §2) and
## report the result to the hit's source.

const CAPSULE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const STANDARD: EnemyDef = preload("res://data/enemies/grunt.tres")
const HEAVY: EnemyDef = preload("res://data/enemies/heavy_dummy.tres")


class Recorder extends Node3D:
	var results: Array[Dictionary] = []
	var classes: Array[int] = []

	func on_hit_resolved(_enemy: Node, hit: Dictionary, result: Dictionary) -> void:
		results.append(result)
		classes.append(Hit.class_of(hit))


var source: Recorder


func before_each() -> void:
	source = Recorder.new()
	add_child_autofree(source)
	source.position = Vector3(0.0, 0.0, -2.0)


func _enemy(definition: EnemyDef = STANDARD, health: float = 1000.0) -> Grunt:
	var enemy: Grunt = CAPSULE.instantiate() as Grunt
	enemy.definition = definition.duplicate() as EnemyDef
	enemy.definition.max_health = health
	enemy.set_ai_enabled(false)
	add_child_autofree(enemy)
	return enemy


func _hit(damage: float = 1.0, hit_class: Hit.HitClass = Hit.HitClass.DIRECT, statuses: Array[Dictionary] = [],
		knockback: Vector3 = Vector3.ZERO) -> Dictionary:
	var hit: Dictionary = Hit.make(damage, knockback, statuses, source, Element.Kind.NONE, Vector3.ZERO,
		hit_class, Hit.next_attack_id())
	hit[Hit.STACK] = &"charge"
	return hit


func test_results_are_reported_to_the_source_with_stacks() -> void:
	var enemy: Grunt = _enemy()
	enemy.take_hit(_hit())
	assert_eq(source.results.size(), 1)
	var result: Dictionary = source.results[0]
	assert_false(result[HitResolution.KILLED])
	assert_true(result[HitResolution.ENHANCEMENT_HIT])
	assert_eq(result[HitResolution.STACKS], 1)
	assert_eq(result[HitResolution.STACK_ID], &"charge")
	assert_eq(enemy.stacks.count, 1)
	assert_true(enemy._pips.visible, "debug pips show tagged enemies")


func test_after_effects_deal_damage_but_add_nothing() -> void:
	var enemy: Grunt = _enemy()
	enemy.take_hit(_hit(5.0, Hit.HitClass.AFTER_EFFECT))
	assert_eq(enemy.health, 995.0)
	assert_eq(enemy.stacks.count, 0)
	assert_false(source.results[0][HitResolution.ENHANCEMENT_HIT])
	assert_eq(source.classes[0], Hit.HitClass.AFTER_EFFECT)


func test_a_killing_hit_still_counts_its_stack_and_pays_off() -> void:
	var enemy: Grunt = _enemy(STANDARD, 10.0)
	enemy.take_hit(_hit(1.0))
	enemy.take_hit(_hit(1.0))
	enemy.take_hit(_hit(50.0))
	var last: Dictionary = source.results[2]
	assert_true(last[HitResolution.KILLED])
	assert_true(last[HitResolution.PAID_OFF], "the kill's own +1 reaches 3 and pays off")
	assert_eq(enemy.state, Grunt.State.DEAD)
	assert_eq(enemy.stacks.count, 0, "death clears stacks after the payoff")


func test_stun_holds_the_enemy_and_reports_control() -> void:
	var enemy: Grunt = _enemy()
	enemy.take_hit(_hit(0.0, Hit.HitClass.AFTER_EFFECT, [StatusSet.stunned(3.0)]))
	assert_true(enemy.has_status(StatusSet.STUNNED))
	assert_eq(enemy.state, Grunt.State.HIT_STUN)
	assert_eq(source.results[0][HitResolution.CONTROL], EnemyControl.ControlState.STUNNED)
	assert_false(enemy.control.can_act())


func test_trapped_enemies_take_hits_and_react_in_place() -> void:
	var enemy: Grunt = _enemy()
	enemy.take_hit(_hit(0.0, Hit.HitClass.JUTSU, [StatusSet.trapped(3.0)]))
	assert_true(enemy.has_status(StatusSet.TRAPPED))
	var start: Vector3 = enemy.global_position
	var kick: Dictionary = _hit(2.0, Hit.HitClass.DIRECT, [], Vector3(8.0, 0.0, 0.0))
	kick[Hit.REACTION] = Hit.Reaction.FLYBACK
	kick[Hit.TRANSLATION] = 2.0
	enemy.take_hit(kick)
	assert_eq(enemy.state, Grunt.State.FLYBACK, "the reaction still plays")
	assert_eq(enemy._reaction_travel, Vector3.ZERO, "but without travel")
	assert_eq(enemy._impulse, Vector3.ZERO, "and without knockback")
	assert_eq(enemy.stacks.count, 2, "trapped enemies take stacks")
	await wait_physics_frames(30)
	assert_almost_eq(enemy.global_position.x, start.x, 0.01)
	assert_eq(enemy.control.control_state(), EnemyControl.ControlState.TRAPPED)
	assert_eq(enemy.state, Grunt.State.HIT_STUN, "held while still trapped after the reaction")


func test_elite_stuns_land_at_half_duration() -> void:
	var enemy: Grunt = _enemy(HEAVY)
	enemy.take_hit(_hit(0.0, Hit.HitClass.AFTER_EFFECT, [StatusSet.stunned(3.0)]))
	assert_almost_eq(enemy.control.stun_remaining, 1.5, 0.0001)
	assert_eq(enemy.state, Grunt.State.HIT_STUN)


func test_boss_resists_crowd_control_and_shakes() -> void:
	var boss_def: EnemyDef = STANDARD.duplicate() as EnemyDef
	boss_def.reaction_resistance = EnemyDef.ReactionResistance.BOSS
	var enemy: Grunt = _enemy(boss_def)
	enemy.take_hit(_hit(1.0, Hit.HitClass.JUTSU, [StatusSet.trapped(3.0)]))
	assert_false(enemy.has_status(StatusSet.TRAPPED))
	assert_true(enemy.control.can_act())
	assert_gt(enemy._shake_remaining, 0.0)


func test_player_relays_results_as_a_signal() -> void:
	var player: PlayerController = preload("res://actors/player/player.tscn").instantiate()
	player.enable_player_input = false
	add_child_autofree(player)
	var seen: Array[Dictionary] = []
	player.hit_resolved.connect(func(_e: Node, _h: Dictionary, r: Dictionary) -> void: seen.append(r))
	var enemy: Grunt = _enemy()
	var hit: Dictionary = Hit.make(1.0, Vector3.ZERO, [], player)
	enemy.take_hit(hit)
	assert_eq(seen.size(), 1)
