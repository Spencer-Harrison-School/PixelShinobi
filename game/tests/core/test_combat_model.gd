extends GutTest
## T-081: the pure combat-model components (docs/tech/combat-model.md): hit classes, the
## re-hit interval, crowd control and enhancement stacks.


func _stack_hit(attack_id: int, hit_class: Hit.HitClass = Hit.HitClass.DIRECT,
		stack: StringName = &"combustion") -> Dictionary:
	var hit: Dictionary = Hit.make(1.0, Vector3.ZERO, [], null, Element.Kind.NONE, Vector3.ZERO, hit_class, attack_id)
	hit[Hit.STACK] = stack
	return hit


# --- Hit classes -------------------------------------------------------------------------

func test_hit_defaults_to_direct_and_carries_class_and_attack_id() -> void:
	var plain: Dictionary = Hit.make(5.0)
	assert_eq(Hit.class_of(plain), Hit.HitClass.DIRECT)
	assert_eq(Hit.attack_id_of(plain), 0)
	var jutsu: Dictionary = Hit.make(5.0, Vector3.ZERO, [], null, Element.Kind.NONE, Vector3.ZERO, Hit.HitClass.JUTSU, 7)
	assert_eq(Hit.class_of(jutsu), Hit.HitClass.JUTSU)
	assert_eq(Hit.attack_id_of(jutsu), 7)
	assert_true(Hit.feeds_enhancements(jutsu))


func test_attack_ids_are_unique_and_after_effects_never_feed_enhancements() -> void:
	var a: int = Hit.next_attack_id()
	var b: int = Hit.next_attack_id()
	assert_ne(a, b)
	var after: Dictionary = Hit.as_after_effect(_stack_hit(a))
	assert_eq(Hit.class_of(after), Hit.HitClass.AFTER_EFFECT)
	assert_false(after.has(Hit.STACK))
	assert_false(Hit.feeds_enhancements(after))


func test_secondary_and_ground_patch_hits_are_after_effects() -> void:
	var lightning: Nature = load("res://data/natures/lightning.tres")
	var p: VerbProfile = NatureVerbs.resolve(lightning)
	assert_eq(Hit.class_of(NatureVerbs.make_hit(p, 10.0, Vector3.RIGHT)), Hit.HitClass.DIRECT)
	var secondary: Dictionary = NatureVerbs.make_secondary_hit(p, 10.0)
	if not secondary.is_empty():
		assert_eq(Hit.class_of(secondary), Hit.HitClass.AFTER_EFFECT)
	var jutsu_profile: VerbProfile = NatureVerbs.resolve(lightning)
	jutsu_profile.is_jutsu = true
	assert_eq(Hit.class_of(NatureVerbs.make_hit(jutsu_profile, 10.0, Vector3.RIGHT)), Hit.HitClass.JUTSU)
	var patch := GroundPatch.new()
	autofree(patch)
	assert_eq(Hit.class_of(patch.tick_hit()), Hit.HitClass.AFTER_EFFECT)


func test_each_jutsu_cast_gets_its_own_attack_id() -> void:
	var a := JutsuCast.create(null, null)
	var b := JutsuCast.create(null, null)
	assert_gt(a.attack_id, 0)
	assert_ne(a.attack_id, b.attack_id)


# --- Re-hit interval ---------------------------------------------------------------------

func test_rehit_once_per_attack_by_default() -> void:
	var tracker := RehitTracker.new()
	assert_false(tracker.has_hit_any())
	assert_true(tracker.try_hit(1))
	assert_true(tracker.try_hit(2))
	tracker.advance(100.0)
	assert_false(tracker.try_hit(1), "INF interval: once per attack")
	tracker.reset()
	assert_true(tracker.try_hit(1))


func test_rehit_interval_allows_repeat_hits_after_the_interval() -> void:
	var tracker := RehitTracker.new(0.1)
	assert_true(tracker.try_hit(1))
	tracker.advance(0.05)
	assert_false(tracker.try_hit(1))
	tracker.advance(0.05)
	assert_true(tracker.try_hit(1))


# --- Crowd control -----------------------------------------------------------------------

func test_stuns_keep_the_longer_duration_and_never_add() -> void:
	var control := EnemyControl.new()
	assert_true(control.apply_stun(1.0))
	assert_true(control.apply_stun(0.5))
	assert_almost_eq(control.stun_remaining, 1.0, 0.0001)
	assert_true(control.apply_stun(2.0))
	assert_almost_eq(control.stun_remaining, 2.0, 0.0001)
	assert_eq(control.control_state(), EnemyControl.ControlState.STUNNED)
	assert_false(control.can_act())
	assert_true(control.takes_knockback())


func test_trap_takes_priority_and_stun_continues_underneath() -> void:
	var control := EnemyControl.new()
	control.apply_stun(3.0)
	control.apply_trap(1.0)
	assert_eq(control.control_state(), EnemyControl.ControlState.TRAPPED)
	assert_false(control.takes_knockback())
	assert_false(control.reaction_travels())
	control.tick(1.0)
	assert_eq(control.control_state(), EnemyControl.ControlState.STUNNED, "stun time left continues after the trap")
	assert_almost_eq(control.stun_remaining, 2.0, 0.0001)
	control.tick(2.0)
	assert_eq(control.control_state(), EnemyControl.ControlState.FREE)
	assert_true(control.can_act())


func test_elites_take_half_duration_then_are_immune_for_a_while() -> void:
	var profile: CrowdControlProfile = load("res://data/combat/crowd_control.tres")
	var control := EnemyControl.new(profile, EnemyDef.ReactionResistance.ELITE)
	assert_true(control.apply_stun(3.0))
	assert_almost_eq(control.stun_remaining, 1.5, 0.0001)
	control.tick(1.5)
	assert_true(control.can_act())
	assert_true(control.is_immune())
	assert_false(control.apply_trap(3.0), "immune right after crowd control ends")
	control.tick(profile.elite_immunity_time)
	assert_false(control.is_immune())
	assert_true(control.apply_trap(3.0))
	assert_almost_eq(control.trap_remaining, 1.5, 0.0001)


func test_bosses_resist_all_crowd_control() -> void:
	var control := EnemyControl.new(load("res://data/combat/crowd_control.tres"), EnemyDef.ReactionResistance.BOSS)
	watch_signals(control)
	assert_false(control.apply_stun(3.0))
	assert_false(control.apply_trap(3.0))
	assert_signal_emit_count(control, "resisted", 2)
	assert_true(control.can_act())


func test_weak_enemies_get_no_immunity() -> void:
	var control := EnemyControl.new(load("res://data/combat/crowd_control.tres"))
	control.apply_stun(1.0)
	control.tick(1.0)
	assert_false(control.is_immune())
	assert_true(control.apply_stun(1.0))


# --- Enhancement stacks ------------------------------------------------------------------

func test_after_effects_are_never_enhancement_hits() -> void:
	var stacks := EnhancementStacks.new()
	var result: Dictionary = stacks.register_hit(_stack_hit(Hit.next_attack_id(), Hit.HitClass.AFTER_EFFECT))
	assert_false(result[HitResolution.ENHANCEMENT_HIT])
	assert_false(result[HitResolution.GAINED])
	assert_eq(stacks.count, 0)


func test_one_attack_instance_gives_one_enhancement_hit_per_interval() -> void:
	var stacks := EnhancementStacks.new()
	var stream: int = Hit.next_attack_id()
	assert_true(stacks.register_hit(_stack_hit(stream, Hit.HitClass.JUTSU))[HitResolution.ENHANCEMENT_HIT])
	stacks.tick(0.1)
	assert_false(stacks.register_hit(_stack_hit(stream, Hit.HitClass.JUTSU))[HitResolution.ENHANCEMENT_HIT],
		"a 10/s stream tick inside the interval is not an enhancement hit")
	assert_eq(stacks.count, 1)
	assert_true(stacks.register_hit(_stack_hit(Hit.next_attack_id()))[HitResolution.ENHANCEMENT_HIT],
		"a separate kick is its own instance")
	assert_eq(stacks.count, 2)
	stacks.tick(0.15)
	assert_true(stacks.register_hit(_stack_hit(stream, Hit.HitClass.JUTSU))[HitResolution.ENHANCEMENT_HIT])


func test_three_gains_pay_off_and_reset() -> void:
	var stacks := EnhancementStacks.new()
	watch_signals(stacks)
	stacks.register_hit(_stack_hit(Hit.next_attack_id()))
	stacks.register_hit(_stack_hit(Hit.next_attack_id()))
	var result: Dictionary = stacks.register_hit(_stack_hit(Hit.next_attack_id()))
	assert_true(result[HitResolution.PAID_OFF])
	assert_eq(result[HitResolution.STACKS], 0)
	assert_eq(stacks.count, 0)
	assert_signal_emit_count(stacks, "gained", 3)
	assert_signal_emitted_with_parameters(stacks, "paid_off", [&"combustion"])


func test_all_stacks_decay_together_after_the_last_gain() -> void:
	var stacks := EnhancementStacks.new()
	stacks.register_hit(_stack_hit(Hit.next_attack_id()))
	stacks.tick(3.0)
	stacks.register_hit(_stack_hit(Hit.next_attack_id()))
	stacks.tick(3.0)
	assert_eq(stacks.count, 2, "a gain restarts the decay timer")
	watch_signals(stacks)
	stacks.tick(1.01)
	assert_eq(stacks.count, 0)
	assert_signal_emitted(stacks, "decayed")


func test_a_hit_without_a_stack_is_still_an_enhancement_hit_but_gains_nothing() -> void:
	var stacks := EnhancementStacks.new()
	var hit: Dictionary = Hit.make(1.0)
	var result: Dictionary = stacks.register_hit(hit)
	assert_true(result[HitResolution.ENHANCEMENT_HIT])
	assert_false(result[HitResolution.GAINED])
	assert_eq(stacks.count, 0)


func test_hits_can_set_their_own_decay() -> void:
	var stacks := EnhancementStacks.new()
	var hit: Dictionary = _stack_hit(Hit.next_attack_id())
	hit[Hit.STACK_DECAY] = 1.0
	stacks.register_hit(hit)
	stacks.tick(1.01)
	assert_eq(stacks.count, 0)
