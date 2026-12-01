extends GutTest
## T-089: Water enhancement (Chakra Flow) unit tests.
## Covers bonus chakra scaling with tagged enemies (including jutsu hits),
## the x0.65 diminishing toggle, stack-3 payoff (light after-effect water damage +
## large chakra burst + reset to 0), and no feedback loops.


class MockEnemy extends Node3D:
	var stacks := EnhancementStacks.new()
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

	func on_hit_resolved(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
		if rules != null:
			rules.on_hit_resolved(enemy, hit, result)


func _make_harness(apply_diminishing: bool = false) -> Dictionary:
	var owner_node := MockOwner.new()
	var word_state := ChakraWordState.new()
	var chakra_bar := ChakraBar.new()
	chakra_bar.spend(90.0) # start at 10/100 so chakra gains are clearly observable
	var rules := EnhancementRules.new()
	owner_node.rules = rules
	owner_node.add_child(rules)
	rules.setup(owner_node, word_state, chakra_bar)

	var nature: Nature = load("res://data/natures/water.tres")
	var word_def: ChakraWordDef = (load("res://data/chakra_words/water_chakra_flow.tres") as ChakraWordDef).duplicate(true)
	var def: ChakraFlowEnhancementDef = word_def.enhancement as ChakraFlowEnhancementDef
	def.apply_diminishing = apply_diminishing

	add_child_autofree(owner_node)
	word_state.activate(word_def, nature)
	var behaviour: ChakraFlowBehaviour = rules.active_behaviour() as ChakraFlowBehaviour
	return {
		"owner": owner_node,
		"word_state": word_state,
		"chakra_bar": chakra_bar,
		"rules": rules,
		"def": def,
		"behaviour": behaviour,
	}


func _make_enemy(pos: Vector3 = Vector3.ZERO) -> MockEnemy:
	var enemy := MockEnemy.new()
	enemy.add_to_group(&"enemies")
	add_child_autofree(enemy)
	enemy.global_position = pos
	return enemy


func _deliver(h: Dictionary, enemy: MockEnemy, hit_class: Hit.HitClass = Hit.HitClass.DIRECT) -> void:
	var hit: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.WATER,
		enemy.global_position, hit_class, Hit.next_attack_id())
	h["rules"].stamp_hit(hit)
	enemy.take_hit(hit)


func test_bonus_chakra_scales_with_tagged_enemies_including_jutsu_hits() -> void:
	var h: Dictionary = _make_harness(false)
	var def: ChakraFlowEnhancementDef = h["def"]
	var bar: ChakraBar = h["chakra_bar"]
	assert_not_null(def)
	assert_not_null(h["behaviour"])

	var a: MockEnemy = _make_enemy(Vector3(0.0, 0.0, 0.0))
	var b: MockEnemy = _make_enemy(Vector3(2.0, 0.0, 0.0))
	var c: MockEnemy = _make_enemy(Vector3(4.0, 0.0, 0.0))

	# Hit A: 1 tagged -> +1 * bonus_per_enemy.
	var before: float = bar.current
	_deliver(h, a, Hit.HitClass.DIRECT)
	assert_almost_eq(bar.current - before, def.bonus_per_enemy * 1.0, 0.001,
		"1 tagged enemy grants 1x bonus_per_enemy")

	# Hit B: 2 tagged -> +2 * bonus_per_enemy.
	before = bar.current
	_deliver(h, b, Hit.HitClass.DIRECT)
	assert_almost_eq(bar.current - before, def.bonus_per_enemy * 2.0, 0.001,
		"2 tagged enemies grant 2x bonus_per_enemy")

	# Jutsu hit on C: 3 tagged -> +3 * bonus_per_enemy (jutsu hits count!).
	before = bar.current
	_deliver(h, c, Hit.HitClass.JUTSU)
	assert_almost_eq(bar.current - before, def.bonus_per_enemy * 3.0, 0.001,
		"Jutsu hit with 3 tagged enemies grants 3x bonus_per_enemy")


func test_diminishing_toggle_controls_repeat_target_scaling() -> void:
	var h: Dictionary = _make_harness(true)
	var def: ChakraFlowEnhancementDef = h["def"]
	var bar: ChakraBar = h["chakra_bar"]
	var a: MockEnemy = _make_enemy(Vector3.ZERO)

	var before: float = bar.current
	_deliver(h, a, Hit.HitClass.DIRECT)
	assert_almost_eq(bar.current - before, def.bonus_per_enemy, 0.001)

	before = bar.current
	_deliver(h, a, Hit.HitClass.DIRECT)
	assert_almost_eq(bar.current - before, def.bonus_per_enemy * bar.diminishing_factor, 0.001,
		"With apply_diminishing=true, repeat hit on same target scales by x0.65")


func test_payoff_at_three_deals_after_effect_water_damage_and_large_chakra_burst() -> void:
	var h: Dictionary = _make_harness(false)
	var def: ChakraFlowEnhancementDef = h["def"]
	var bar: ChakraBar = h["chakra_bar"]
	var beh: ChakraFlowBehaviour = h["behaviour"]
	var a: MockEnemy = _make_enemy(Vector3.ZERO)

	_deliver(h, a) # stack 1
	_deliver(h, a) # stack 2
	var before_payoff: float = bar.current
	_deliver(h, a) # stack 3 -> payoff + reset to 0

	assert_eq(a.stacks.count, 0, "Saturated stacks reset to 0 after payoff")
	assert_eq(beh.payoffs_triggered, 1)
	assert_almost_eq(bar.current - before_payoff, def.payoff_chakra_burst, 0.001,
		"Payoff grants large chakra burst (and 0 tagged remain so no extra per-enemy bonus)")
	assert_eq(a.received_hits.size(), 4, "3 direct hits + 1 after-effect payoff hit")
	var payoff_hit: Dictionary = a.received_hits[3]
	assert_eq(Hit.class_of(payoff_hit), Hit.HitClass.AFTER_EFFECT, "Payoff water hit must be AFTER_EFFECT")
	assert_almost_eq(Hit.damage_of(payoff_hit), def.payoff_damage, 0.001)
	assert_eq(a.stacks.count, 0, "After-effect payoff hit must not re-add Saturated stacks")
