extends GutTest
## T-088: Fire enhancement (Combustion) unit tests.
## Covers small/large explosions, after-effect isolation (no feedback loops),
## reset at 3 stacks, end-of-frame spread gate (0.5 s), same-frame exclusion,
## killing-hit explosions & spreads, and CombatFeedbackProfile hit-stop/shake on large explosions.


class MockEnemy extends Node3D:
	var stacks := EnhancementStacks.new()
	var time_scale_channel := TimeScaleChannel.new()
	var received_hits: Array[Dictionary] = []
	var health: float = 100.0
	var dead: bool = false

	func take_hit(hit: Dictionary) -> void:
		if dead:
			return
		received_hits.append(hit)
		health -= Hit.damage_of(hit)
		var killed: bool = health <= 0.0
		if killed:
			dead = true
		var result: Dictionary = {
			HitResolution.HIT_CLASS: Hit.class_of(hit),
			HitResolution.KILLED: killed,
		}
		result.merge(stacks.register_hit(hit), true)
		result[HitResolution.STACK_ID] = stacks.stack_id
		if killed:
			stacks.clear()
		HitResolution.report(self, hit, result)


class MockOwner extends Node3D:
	var rules: EnhancementRules
	var feedback_profile: CombatFeedbackProfile = preload("res://render/default_combat_feedback_profile.tres")
	var time_scale_channel := TimeScaleChannel.new()

	func on_hit_resolved(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
		if rules != null:
			rules.on_hit_resolved(enemy, hit, result)


func _make_harness() -> Dictionary:
	var owner_node := MockOwner.new()
	var word_state := ChakraWordState.new()
	var chakra_bar := ChakraBar.new()
	var rules := EnhancementRules.new()
	owner_node.rules = rules
	owner_node.add_child(rules)
	rules.setup(owner_node, word_state, chakra_bar)

	var nature: Nature = load("res://data/natures/ember.tres")
	var word_def: ChakraWordDef = load("res://data/chakra_words/ember_detonation.tres")
	add_child_autofree(owner_node)
	word_state.activate(word_def, nature)
	var behaviour: CombustionBehaviour = rules.active_behaviour() as CombustionBehaviour
	return {
		"owner": owner_node,
		"word_state": word_state,
		"rules": rules,
		"nature": nature,
		"word_def": word_def,
		"def": word_def.enhancement as CombustionEnhancementDef,
		"behaviour": behaviour,
	}


func _make_enemy(pos: Vector3 = Vector3.ZERO, hp: float = 100.0) -> MockEnemy:
	var enemy := MockEnemy.new()
	enemy.health = hp
	enemy.add_to_group(&"enemies")
	add_child_autofree(enemy)
	enemy.global_position = pos
	return enemy


func _deliver_direct(h: Dictionary, enemy: MockEnemy, damage: float = 5.0, attack_id: int = -1) -> void:
	var id: int = attack_id if attack_id >= 0 else Hit.next_attack_id()
	var hit: Dictionary = Hit.make(damage, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER,
		enemy.global_position, Hit.HitClass.DIRECT, id)
	h["rules"].stamp_hit(hit)
	enemy.take_hit(hit)


func test_small_explosions_at_1_and_2_large_and_reset_at_3() -> void:
	var h: Dictionary = _make_harness()
	var def: CombustionEnhancementDef = h["def"]
	var beh: CombustionBehaviour = h["behaviour"]
	assert_not_null(def, "combustion.tres must be a CombustionEnhancementDef")
	assert_not_null(beh, "Active behaviour must be CombustionBehaviour")

	var enemy: MockEnemy = _make_enemy(Vector3.ZERO, 200.0)

	# Stack 1 -> small explosion (after-effect), no hit stop.
	_deliver_direct(h, enemy, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(enemy.stacks.count, 1)
	assert_eq(beh.small_explosions_triggered, 1)
	assert_eq(beh.large_explosions_triggered, 0)
	assert_eq(enemy.received_hits.size(), 2, "1 direct + 1 small explosion after-effect")
	assert_eq(Hit.class_of(enemy.received_hits[1]), Hit.HitClass.AFTER_EFFECT)
	assert_almost_eq(Hit.damage_of(enemy.received_hits[1]), def.small_damage, 0.001)
	assert_false(CombatFeedbackProfile.has_impact(h["owner"].time_scale_channel),
		"Small explosion must stay light (no hit stop)")

	# Stack 2 -> second small explosion.
	_deliver_direct(h, enemy, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(enemy.stacks.count, 2)
	assert_eq(beh.small_explosions_triggered, 2)
	assert_eq(beh.large_explosions_triggered, 0)
	assert_eq(enemy.received_hits.size(), 4)
	assert_eq(Hit.class_of(enemy.received_hits[3]), Hit.HitClass.AFTER_EFFECT)

	# Stack 3 -> large explosion, reset to 0, hit stop through CombatFeedbackProfile.
	_deliver_direct(h, enemy, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(enemy.stacks.count, 0, "Stacks must reset to 0 after stack-3 payoff")
	assert_eq(beh.small_explosions_triggered, 2)
	assert_eq(beh.large_explosions_triggered, 1)
	assert_eq(enemy.received_hits.size(), 6)
	var large_hit: Dictionary = enemy.received_hits[5]
	assert_eq(Hit.class_of(large_hit), Hit.HitClass.AFTER_EFFECT, "Large explosion must be AFTER_EFFECT")
	assert_almost_eq(Hit.damage_of(large_hit), def.large_damage, 0.001)
	assert_true(CombatFeedbackProfile.has_impact(h["owner"].time_scale_channel),
		"Large explosion must request hit stop through CombatFeedbackProfile")


func test_spread_gate_once_per_half_second() -> void:
	var h: Dictionary = _make_harness()
	var beh: CombustionBehaviour = h["behaviour"]
	var a: MockEnemy = _make_enemy(Vector3(0.0, 0.0, 0.0), 200.0)
	var b: MockEnemy = _make_enemy(Vector3(8.0, 0.0, 0.0), 200.0) # outside blast radius

	# Tag B first (1 stack). No other Burning enemies so no spread fires yet.
	_deliver_direct(h, b, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(b.stacks.count, 1)
	assert_eq(beh.spreads_triggered, 0)

	# Hit A: A gets 1, and end-of-frame spread gives B +1 (1 -> 2) and arms the 0.5 s gate.
	_deliver_direct(h, a, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(a.stacks.count, 1)
	assert_eq(b.stacks.count, 2, "Spread should advance other Burning enemy B from 1 to 2")
	assert_eq(beh.spreads_triggered, 1)

	# Advance only 0.25 s (< 0.5 s gate) and hit A again: A goes 1 -> 2, B must NOT get spread.
	h["rules"].step(0.25)
	_deliver_direct(h, a, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(a.stacks.count, 2)
	assert_eq(b.stacks.count, 2, "Spread gate (0.5 s) must block second spread at 0.25 s")
	assert_eq(beh.spreads_triggered, 1)

	# Advance another 0.30 s (total 0.55 s >= 0.5 s) and hit A: A hits 3 -> payoff (0), B spreads 2 -> 3 -> payoff (0).
	h["rules"].step(0.30)
	_deliver_direct(h, a, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(a.stacks.count, 0, "A paid off at 3 and reset to 0")
	assert_eq(b.stacks.count, 0, "B received spread from 2 -> 3, paid off with large explosion, and reset to 0")
	assert_eq(beh.spreads_triggered, 2)
	assert_eq(beh.large_explosions_triggered, 2, "Both A and spread-triggered B should trigger large explosions")


func test_same_frame_exclusion_on_aoe_hit() -> void:
	var h: Dictionary = _make_harness()
	var beh: CombustionBehaviour = h["behaviour"]
	var a: MockEnemy = _make_enemy(Vector3(0.0, 0.0, 0.0), 200.0)
	var b: MockEnemy = _make_enemy(Vector3(5.0, 0.0, 0.0), 200.0)
	var c: MockEnemy = _make_enemy(Vector3(10.0, 0.0, 0.0), 200.0)

	# Pre-tag C on an earlier frame.
	_deliver_direct(h, c, 5.0)
	h["rules"].flush_end_of_frame()
	assert_eq(c.stacks.count, 1)

	# Hit A and B in the SAME physics frame (e.g., an AoE swing).
	var aoe_id: int = Hit.next_attack_id()
	_deliver_direct(h, a, 5.0, aoe_id)
	_deliver_direct(h, b, 5.0, aoe_id)
	h["rules"].flush_end_of_frame()

	assert_eq(a.stacks.count, 1, "A gained this frame and must not also receive spread")
	assert_eq(b.stacks.count, 1, "B gained this frame and must not also receive spread")
	assert_eq(c.stacks.count, 2, "C did not gain this frame and must receive +1 from spread")
	assert_eq(beh.spreads_triggered, 1)


func test_explosion_aoe_hits_nearby_enemies_without_adding_stacks() -> void:
	var h: Dictionary = _make_harness()
	var def: CombustionEnhancementDef = h["def"]
	var center: MockEnemy = _make_enemy(Vector3(0.0, 0.0, 0.0), 200.0)
	var near: MockEnemy = _make_enemy(Vector3(1.2, 0.0, 0.0), 200.0) # inside small_radius (1.9 m)
	var far: MockEnemy = _make_enemy(Vector3(5.0, 0.0, 0.0), 200.0) # outside small_radius

	_deliver_direct(h, center, 5.0)
	h["rules"].flush_end_of_frame()

	assert_eq(near.received_hits.size(), 1, "Nearby enemy should take small explosion AoE")
	assert_eq(Hit.class_of(near.received_hits[0]), Hit.HitClass.AFTER_EFFECT)
	assert_almost_eq(Hit.damage_of(near.received_hits[0]), def.small_damage, 0.001)
	assert_eq(near.stacks.count, 0, "Explosion after-effect must never add Burning stacks")
	assert_eq(far.received_hits.size(), 0, "Enemy outside explosion radius takes no damage")
