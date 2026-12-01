extends GutTest
## T-090: Lightning enhancement (Overcharge) unit tests.
## Covers movement-speed cap, uncapped attack-speed stat, animation playback-rate limit,
## input-buffer preservation under high attack speed, and stack-3 payoff stun through
## EnemyControl (weak full duration, elite x0.5 + immunity, boss immune).


class MockEnemy extends Node3D:
	var stacks := EnhancementStacks.new()
	var statuses := StatusSet.new()
	var control := EnemyControl.new()
	var received_hits: Array[Dictionary] = []
	var health: float = 100.0
	var dead: bool = false

	func _init(tier: EnemyDef.ReactionResistance = EnemyDef.ReactionResistance.WEAK) -> void:
		control.profile = load("res://data/combat/crowd_control.tres")
		control.tier = tier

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
		else:
			HitResolution.apply_statuses(hit, statuses, control)
		result[HitResolution.CONTROL] = control.control_state()
		HitResolution.report(self, hit, result)


class MockOwner extends Node3D:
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


func _make_harness() -> Dictionary:
	var owner_node := MockOwner.new()
	var word_state := ChakraWordState.new()
	var chakra_bar := ChakraBar.new()
	var rules := EnhancementRules.new()
	owner_node.rules = rules
	owner_node.add_child(rules)
	rules.setup(owner_node, word_state, chakra_bar)

	var nature: Nature = load("res://data/natures/lightning.tres")
	var word_def: ChakraWordDef = load("res://data/chakra_words/lightning_overcharge.tres")
	add_child_autofree(owner_node)
	word_state.activate(word_def, nature)
	var behaviour: OverchargeBehaviour = rules.active_behaviour() as OverchargeBehaviour
	return {
		"owner": owner_node,
		"word_state": word_state,
		"rules": rules,
		"def": word_def.enhancement as OverchargeEnhancementDef,
		"behaviour": behaviour,
	}


func _make_enemy(tier: EnemyDef.ReactionResistance = EnemyDef.ReactionResistance.WEAK, pos: Vector3 = Vector3.ZERO) -> MockEnemy:
	var enemy := MockEnemy.new(tier)
	enemy.add_to_group(&"enemies")
	add_child_autofree(enemy)
	enemy.global_position = pos
	return enemy


func _deliver(h: Dictionary, enemy: MockEnemy) -> void:
	var hit: Dictionary = Hit.make(5.0, Vector3.ZERO, [], h["owner"], Element.Kind.LIGHTNING,
		enemy.global_position, Hit.HitClass.DIRECT, Hit.next_attack_id())
	h["rules"].stamp_hit(hit)
	enemy.take_hit(hit)


func test_move_speed_is_capped_and_attack_speed_is_uncapped() -> void:
	var h: Dictionary = _make_harness()
	var def: OverchargeEnhancementDef = h["def"]
	var owner_node: MockOwner = h["owner"] as MockOwner
	assert_not_null(def)
	assert_not_null(h["behaviour"])

	# Tag 10 enemies: move speed = 1.0 + 10*0.08 = 1.80 -> capped to 1.40;
	# attack speed = 1.0 + 10*0.12 = 2.20 -> uncapped!
	for i: int in range(10):
		var e: MockEnemy = _make_enemy(EnemyDef.ReactionResistance.WEAK, Vector3(float(i), 0.0, 0.0))
		_deliver(h, e)
	h["rules"].step(0.016)
	assert_almost_eq(owner_node.move_mult, def.move_speed_cap, 0.001,
		"Movement speed must respect Overcharge move_speed_cap")
	assert_almost_eq(owner_node.attack_mult, 1.0 + 10.0 * def.attack_speed_per_enemy, 0.001,
		"Attack speed stat must remain uncapped")

	# Tag 5 more (15 total): move stays capped, attack speed keeps climbing!
	for i: int in range(5):
		var e: MockEnemy = _make_enemy(EnemyDef.ReactionResistance.WEAK, Vector3(float(i + 10), 0.0, 0.0))
		_deliver(h, e)
	h["rules"].step(0.016)
	assert_almost_eq(owner_node.move_mult, def.move_speed_cap, 0.001)
	assert_almost_eq(owner_node.attack_mult, 1.0 + 15.0 * def.attack_speed_per_enemy, 0.001)


func test_payoff_stuns_through_enemy_control_with_tier_resistance() -> void:
	var h: Dictionary = _make_harness()
	var def: OverchargeEnhancementDef = h["def"]

	# Weak enemy: full stun duration.
	var weak: MockEnemy = _make_enemy(EnemyDef.ReactionResistance.WEAK)
	for _i: int in range(3):
		_deliver(h, weak)
	assert_eq(weak.stacks.count, 0, "Stacks reset to 0 on payoff")
	assert_true(weak.control.is_stunned(), "Weak enemy must be stunned through EnemyControl")
	assert_almost_eq(weak.control.stun_remaining, def.payoff_stun_duration, 0.01)
	assert_eq(Hit.class_of(weak.received_hits[3]), Hit.HitClass.AFTER_EFFECT,
		"Overcharge payoff hit must be AFTER_EFFECT")

	# Elite enemy: x0.5 stun duration, then 4 s CC immunity window after stun expires.
	var elite: MockEnemy = _make_enemy(EnemyDef.ReactionResistance.ELITE)
	for _i: int in range(3):
		_deliver(h, elite)
	assert_true(elite.control.is_stunned(), "Elite enemy must be stunned at half duration")
	assert_almost_eq(elite.control.stun_remaining, def.payoff_stun_duration * 0.5, 0.01)
	elite.control.tick(def.payoff_stun_duration * 0.5 + 0.05)
	assert_false(elite.control.is_stunned(), "Elite stun expires")
	assert_true(elite.control.is_immune(), "Elite enters CC immunity window after stun")
	for _i: int in range(3):
		_deliver(h, elite)
	assert_false(elite.control.is_stunned(), "Elite immunity window blocks immediate re-stun")

	# Boss enemy: immune to stun, still takes after-effect lightning damage.
	var boss: MockEnemy = _make_enemy(EnemyDef.ReactionResistance.BOSS)
	for _i: int in range(3):
		_deliver(h, boss)
	assert_false(boss.control.is_stunned(), "Boss is immune to Overcharge stun")
	assert_eq(boss.received_hits.size(), 4, "Boss still receives after-effect payoff damage")


func test_playback_rate_limit_and_input_buffer_preserved_at_high_attack_speed() -> void:
	var player_scene: PackedScene = load("res://actors/player/player.tscn")
	var player: PlayerController = player_scene.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)

	# Extreme uncapped attack speed stat (3.5x) -> playback rate clamps cleanly to animator limit (2.2x).
	player.set_attack_speed_multiplier(3.5)
	assert_almost_eq(player.attack_speed_multiplier(), 3.5, 0.001, "Stat itself stays uncapped")
	assert_almost_eq(player.effective_attack_playback_rate(), player.animator.max_attack_playback_rate, 0.001,
		"Playback rate clamps to animator.max_attack_playback_rate")

	# Input buffer decays on unscaled actor time, NOT multiplied by attack speed.
	var router := TaijutsuRouter.new(player.taijutsu_style)
	assert_true(router.press_light())
	router.press_light() # buffers next light (style.input_buffer = 0.3 s)
	assert_true(router.has_buffered_input())
	# Advance move by 0.08 s (at 2.2x = 0.176 s move time), but real actor delta is only 0.08 s.
	router.advance(0.08 * 2.2, 0.08)
	assert_true(router.has_buffered_input(), "High attack speed must not prematurely expire buffered input")
