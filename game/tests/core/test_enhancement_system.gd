extends GutTest
## T-085: Enhancement system scaffolding unit tests.
## Exercises EnhancementDef, EnhancementRules, EnhancementBehaviour hooks, ChakraBar.grant_bonus,
## player speed modifiers, StackPips nature coloring, and the required invariants.


class MockEnemy extends Node3D:
	var stacks := EnhancementStacks.new()
	var received_hits: Array[Dictionary] = []
	var health: float = 100.0

	func take_hit(hit: Dictionary) -> void:
		received_hits.append(hit)
		health -= Hit.damage_of(hit)
		var result: Dictionary = {
			HitResolution.HIT_CLASS: Hit.class_of(hit),
			HitResolution.KILLED: health <= 0.0,
		}
		result.merge(stacks.register_hit(hit), true)
		result[HitResolution.STACK_ID] = stacks.stack_id
		HitResolution.report(self, hit, result)


class MockOwner extends Node:
	var rules: EnhancementRules
	var move_mult: float = 1.0
	var attack_mult: float = 1.0

	func on_hit_resolved(enemy: Node, hit: Dictionary, result: Dictionary) -> void:
		if rules != null:
			rules.on_hit_resolved(enemy, hit, result)

	func set_move_speed_multiplier(multiplier: float, max_cap: float = INF) -> void:
		move_mult = maxf(0.1, multiplier)
		if is_finite(max_cap) and max_cap > 0.0:
			move_mult = minf(move_mult, max_cap)

	func set_attack_speed_multiplier(multiplier: float, max_cap: float = INF) -> void:
		attack_mult = maxf(0.1, multiplier)
		if is_finite(max_cap) and max_cap > 0.0:
			attack_mult = minf(attack_mult, max_cap)

	func reset_speed_multipliers() -> void:
		move_mult = 1.0
		attack_mult = 1.0


## Test enhancement behaviour that exercises every hook:
## - on_gain: records gains
## - on_payoff: deals an after-effect payoff hit through rules.deal_after_effect()
## - on_enhancement_hit: grants bonus chakra and arms end-of-frame spread
## - end_of_frame: spreads +1 to every OTHER tagged enemy that did NOT gain this frame
## - tick: sets move speed (capped at 1.4x) and attack speed (uncapped) from tagged_count
class MockEnhancementBehaviour extends EnhancementBehaviour:
	var gains: Array[Dictionary] = []
	var payoffs: Array[Node] = []
	var enhancement_hits: Array[Node] = []
	var end_of_frame_runs: int = 0
	var last_frame_gainers: Array[Node] = []
	var last_tick_tagged: int = -1
	var spread_armed: bool = false
	var spread_enabled: bool = false
	var payoff_damage: float = 15.0
	var bonus_chakra_per_tagged: float = 2.0

	func on_gain(enemy: Node, count: int) -> void:
		gains.append({"enemy": enemy, "count": count})

	func on_payoff(enemy: Node) -> void:
		payoffs.append(enemy)
		rules.deal_after_effect(enemy, payoff_damage)

	func on_enhancement_hit(enemy: Node, _hit: Dictionary) -> void:
		enhancement_hits.append(enemy)
		if bonus_chakra_per_tagged > 0.0:
			rules.grant_bonus_chakra(bonus_chakra_per_tagged * rules.tagged_count(), enemy.get_instance_id(), false)
		if spread_enabled:
			spread_armed = true

	func end_of_frame() -> void:
		end_of_frame_runs += 1
		last_frame_gainers = rules.gained_this_frame()
		if not spread_armed:
			return
		spread_armed = false
		for enemy: Node in rules.tagged_enemies():
			if rules.gained_this_frame_has(enemy):
				continue
			rules.apply_stack(enemy, false)

	func tick(_delta: float, tagged_count: int) -> void:
		last_tick_tagged = tagged_count
		rules.set_move_speed_multiplier(1.0 + 0.15 * tagged_count, 1.4)
		rules.set_attack_speed_multiplier(1.0 + 0.25 * tagged_count)


func _make_harness() -> Dictionary:
	var owner_node := MockOwner.new()
	var word_state := ChakraWordState.new()
	var chakra_bar := ChakraBar.new()
	chakra_bar.spend(60.0) # start at 40/100 so bonus chakra is observable
	var rules := EnhancementRules.new()
	owner_node.rules = rules
	owner_node.add_child(rules)
	rules.setup(owner_node, word_state, chakra_bar)

	var nature := Nature.new()
	nature.id = &"ember"
	nature.element = Element.Kind.EMBER
	nature.effect_color = Color(1.0, 0.48, 0.24, 1.0)

	var enh_def := EnhancementDef.new()
	enh_def.stack_id = &"test_mark"
	enh_def.pip_color = nature.effect_color
	enh_def.decay_time = 4.0
	enh_def.behaviour_script = MockEnhancementBehaviour

	var word_def := ChakraWordDef.new()
	word_def.id = &"test_word"
	word_def.word_kind = ChakraWordDef.WordKind.ENHANCEMENT
	word_def.nature_element = Element.Kind.EMBER
	word_def.recipe = [0, 1, 0]
	word_def.duration = 30.0
	word_def.enhancement = enh_def

	add_child_autofree(owner_node)
	return {
		"owner": owner_node,
		"word_state": word_state,
		"chakra_bar": chakra_bar,
		"rules": rules,
		"nature": nature,
		"enh_def": enh_def,
		"word_def": word_def,
	}


func _make_enemy() -> MockEnemy:
	var enemy := MockEnemy.new()
	add_child_autofree(enemy)
	return enemy


func test_no_stacks_added_while_enhancement_inactive() -> void:
	var h: Dictionary = _make_harness()
	var enemy: MockEnemy = _make_enemy()
	var hit: Dictionary = Hit.make(10.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
		Hit.HitClass.DIRECT, Hit.next_attack_id())
	h["rules"].stamp_hit(hit)
	assert_false(hit.has(Hit.STACK), "Inactive enhancement must not stamp hits")

	enemy.take_hit(hit)
	assert_eq(enemy.stacks.count, 0, "Enemy must gain 0 stacks while enhancement is inactive")
	assert_null(h["rules"].active_behaviour(), "No behaviour active while enhancement is inactive")


func test_all_hooks_run_and_payoff_hits_are_after_effects() -> void:
	var h: Dictionary = _make_harness()
	h["word_state"].activate(h["word_def"], h["nature"])
	var enemy: MockEnemy = _make_enemy()

	for i: int in range(3):
		var hit: Dictionary = Hit.make(10.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
			Hit.HitClass.DIRECT, Hit.next_attack_id())
		h["rules"].stamp_hit(hit)
		enemy.take_hit(hit)
		h["rules"].flush_end_of_frame()

	var behaviour: MockEnhancementBehaviour = h["rules"].active_behaviour() as MockEnhancementBehaviour
	assert_not_null(behaviour)
	assert_eq(behaviour.gains.size(), 3, "on_gain should fire on stacks 1, 2, 3")
	assert_eq(behaviour.gains[0]["count"], 1)
	assert_eq(behaviour.gains[1]["count"], 2)
	assert_eq(behaviour.gains[2]["count"], 3)
	assert_eq(behaviour.payoffs.size(), 1, "on_payoff should fire once at 3 stacks")
	assert_eq(behaviour.enhancement_hits.size(), 3, "on_enhancement_hit should fire on all 3 direct hits")
	assert_eq(behaviour.end_of_frame_runs, 3, "end_of_frame should run once per flushed frame")
	assert_eq(enemy.stacks.count, 0, "Stacks reset to 0 after payoff")

	# 3 direct hits + 1 payoff hit = 4 hits received; payoff must be AFTER_EFFECT and must NOT add a stack.
	assert_eq(enemy.received_hits.size(), 4, "Payoff should deliver an extra after-effect hit")
	var payoff_hit: Dictionary = enemy.received_hits[3]
	assert_eq(Hit.class_of(payoff_hit), Hit.HitClass.AFTER_EFFECT, "Payoff hit must be AFTER_EFFECT")
	assert_eq(Hit.damage_of(payoff_hit), 15.0)
	assert_eq(enemy.stacks.count, 0, "After-effect payoff hit must never re-add stacks")


func test_existing_stacks_keep_decaying_after_enhancement_ends() -> void:
	var h: Dictionary = _make_harness()
	h["word_state"].activate(h["word_def"], h["nature"])
	var enemy: MockEnemy = _make_enemy()

	# Apply 2 stacks while active.
	for _i: int in range(2):
		var hit: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
			Hit.HitClass.DIRECT, Hit.next_attack_id())
		h["rules"].stamp_hit(hit)
		enemy.take_hit(hit)
	assert_eq(enemy.stacks.count, 2)
	assert_almost_eq(enemy.stacks.decay_remaining, 4.0, 0.01)

	# Expire the enhancement (30 s duration).
	h["word_state"].advance(31.0)
	h["rules"].step(0.016)
	assert_false(h["rules"].is_active(), "Enhancement should now be inactive")
	assert_eq(enemy.stacks.count, 2, "Existing stacks remain immediately after enhancement ends")

	# New hits while inactive add no stacks and do not refresh decay.
	enemy.stacks.tick(2.0)
	assert_almost_eq(enemy.stacks.decay_remaining, 2.0, 0.01)
	var inactive_hit: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
		Hit.HitClass.DIRECT, Hit.next_attack_id())
	h["rules"].stamp_hit(inactive_hit)
	enemy.take_hit(inactive_hit)
	assert_eq(enemy.stacks.count, 2, "Hit after enhancement ended must not add stacks")
	assert_almost_eq(enemy.stacks.decay_remaining, 2.0, 0.01, "Hit after enhancement ended must not refresh decay")

	# Remaining decay time ticks down to 0 and clears stacks.
	enemy.stacks.tick(2.1)
	assert_eq(enemy.stacks.count, 0, "Existing stacks must finish decaying to 0")


func test_end_of_frame_same_frame_exclusion() -> void:
	var h: Dictionary = _make_harness()
	h["word_state"].activate(h["word_def"], h["nature"])
	var behaviour: MockEnhancementBehaviour = h["rules"].active_behaviour() as MockEnhancementBehaviour
	var enemy_a: MockEnemy = _make_enemy()
	var enemy_b: MockEnemy = _make_enemy()
	var enemy_c: MockEnemy = _make_enemy()

	# Pre-tag enemy_c on an earlier frame so it has 1 stack.
	var prep_hit: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
		Hit.HitClass.DIRECT, Hit.next_attack_id())
	h["rules"].stamp_hit(prep_hit)
	enemy_c.take_hit(prep_hit)
	h["rules"].flush_end_of_frame()
	assert_eq(enemy_c.stacks.count, 1)

	# Now enable spread and hit enemy_a and enemy_b in the SAME physics frame (e.g. an AoE swing).
	behaviour.spread_enabled = true
	var aoe_id: int = Hit.next_attack_id()
	var hit_a: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
		Hit.HitClass.DIRECT, aoe_id)
	var hit_b: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.EMBER, Vector3.ZERO,
		Hit.HitClass.DIRECT, aoe_id)
	h["rules"].stamp_hit(hit_a)
	h["rules"].stamp_hit(hit_b)
	enemy_a.take_hit(hit_a)
	enemy_b.take_hit(hit_b)

	# Flush end of frame: enemy_c should get +1 from spread (1 -> 2), while enemy_a and enemy_b
	# are excluded because they already gained this frame (both stay at 1).
	h["rules"].flush_end_of_frame()
	assert_eq(enemy_a.stacks.count, 1, "Enemy A gained this frame and must be excluded from same-frame spread")
	assert_eq(enemy_b.stacks.count, 1, "Enemy B gained this frame and must be excluded from same-frame spread")
	assert_eq(enemy_c.stacks.count, 2, "Previously tagged Enemy C must receive +1 from spread")


func test_tick_updates_speed_multipliers_and_resets_on_expiry() -> void:
	var h: Dictionary = _make_harness()
	h["word_state"].activate(h["word_def"], h["nature"])
	var owner_node: MockOwner = h["owner"] as MockOwner

	# Tag 4 enemies: move speed = 1.0 + 4*0.15 = 1.6 capped to 1.4; attack speed = 1.0 + 4*0.25 = 2.0 uncapped.
	for _i: int in range(4):
		var enemy: MockEnemy = _make_enemy()
		var hit: Dictionary = Hit.make(5.0, Vector3.ZERO, [], owner_node, Element.Kind.EMBER, Vector3.ZERO,
			Hit.HitClass.DIRECT, Hit.next_attack_id())
		h["rules"].stamp_hit(hit)
		enemy.take_hit(hit)
	h["rules"].step(0.016)
	var behaviour: MockEnhancementBehaviour = h["rules"].active_behaviour() as MockEnhancementBehaviour
	assert_eq(behaviour.last_tick_tagged, 4)
	assert_almost_eq(owner_node.move_mult, 1.4, 0.001, "Move speed multiplier must respect cap")
	assert_almost_eq(owner_node.attack_mult, 2.0, 0.001, "Attack speed multiplier is uncapped")

	# Expiring the enhancement resets speed multipliers back to 1.0.
	h["word_state"].advance(31.0)
	h["rules"].step(0.016)
	assert_almost_eq(owner_node.move_mult, 1.0, 0.001, "Move speed resets when enhancement ends")
	assert_almost_eq(owner_node.attack_mult, 1.0, 0.001, "Attack speed resets when enhancement ends")


func test_chakra_bar_grant_bonus_skip_and_apply_diminishing() -> void:
	var bar := ChakraBar.new()
	bar.spend(80.0) # 20/100
	# Two bonus grants skipping diminishing both add full 10.
	assert_almost_eq(bar.grant_bonus(10.0, 42, false), 10.0, 0.001)
	assert_almost_eq(bar.grant_bonus(10.0, 42, false), 10.0, 0.001)
	assert_almost_eq(bar.current, 40.0, 0.001)

	# With apply_diminishing = true, second hit on same target diminishes by 0.65.
	assert_almost_eq(bar.grant_bonus(10.0, 99, true), 10.0, 0.001)
	assert_almost_eq(bar.grant_bonus(10.0, 99, true), 6.5, 0.001)

	# Weaving pauses bonus chakra too.
	bar.set_weaving(true)
	assert_almost_eq(bar.grant_bonus(10.0, 42, false), 0.0, 0.001)


func test_nature_enhancement_words_link_to_defs_and_color_pips() -> void:
	var fire_word: ChakraWordDef = load("res://data/chakra_words/ember_detonation.tres")
	var water_word: ChakraWordDef = load("res://data/chakra_words/tide_abyssal_cleave.tres")
	var lightning_word: ChakraWordDef = load("res://data/chakra_words/spark_volt_velocity.tres")

	assert_not_null(fire_word.enhancement)
	assert_eq(fire_word.enhancement.stack_id, &"combustion")
	assert_not_null(water_word.enhancement)
	assert_eq(water_word.enhancement.stack_id, &"saturation")
	assert_not_null(lightning_word.enhancement)
	assert_eq(lightning_word.enhancement.stack_id, &"charge")

	var pips := StackPips.new()
	add_child_autofree(pips)
	pips.show_stacks(2, lightning_word.enhancement.pip_color)
	assert_true(pips.visible)
	assert_eq(pips.text, "●●○")
	assert_eq(pips.modulate, lightning_word.enhancement.pip_color)


func test_player_controller_owns_rules_and_speed_hooks() -> void:
	var player_scene: PackedScene = load("res://actors/player/player.tscn")
	var player: PlayerController = player_scene.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)

	assert_not_null(player.enhancement_rules, "PlayerController must own an EnhancementRules child node")
	assert_eq(player.enhancement_rules.get_parent(), player)

	# Speed modifier hooks with cap.
	var base_speed: float = player.move_speed
	player.set_move_speed_multiplier(1.8, 1.35)
	assert_almost_eq(player.move_speed_multiplier(), 1.35, 0.001)
	assert_almost_eq(player.effective_move_speed(), base_speed * 1.35, 0.001)
	player.set_attack_speed_multiplier(1.6)
	assert_almost_eq(player.attack_speed_multiplier(), 1.6, 0.001)
	player.reset_speed_multipliers()
	assert_almost_eq(player.move_speed_multiplier(), 1.0, 0.001)
	assert_almost_eq(player.attack_speed_multiplier(), 1.0, 0.001)

	# Activating Fire's enhancement word activates rules and stamps melee hits onto a TrainingDummy.
	var fire: Nature = load("res://data/natures/ember.tres")
	var fire_word: ChakraWordDef = load("res://data/chakra_words/ember_detonation.tres")
	player.set_nature(fire)
	assert_true(player.chakra_word.activate(fire_word, fire))
	assert_true(player.enhancement_rules.is_active())

	var dummy := TrainingDummy.new()
	add_child_autofree(dummy)
	var move: TaijutsuMove = player.taijutsu_style.moves[0]
	MeleeHitbox.deliver_move_hit(move, fire, dummy, Vector3.FORWARD, player, self, Vector3.INF, null,
		Hit.next_attack_id(), player.enhancement_rules.active_definition())
	assert_eq(dummy.stacks.count, 1, "Melee hit while enhancement active adds 1 stack")
	assert_eq(dummy.stacks.stack_id, &"combustion")
	assert_eq(dummy.stacks.color, fire_word.enhancement.pip_color)
	assert_true(dummy._pips.visible)
	assert_eq(dummy._pips.modulate, fire_word.enhancement.pip_color)

