extends GutTest
const PARTNER: PackedScene = preload("res://actors/enemies/sparring_partner.tscn")
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")

func partner() -> SparringPartner:
	var enemy: SparringPartner = PARTNER.instantiate() as SparringPartner
	enemy.definition = preload("res://data/enemies/sparring_partner.tres")
	add_child_autofree(enemy)
	enemy.set_ai_enabled(false)
	return enemy

func test_cosmetic_deflection_preserves_damage_stun_and_push() -> void:
	var enabled: SparringPartner = partner()
	var disabled: SparringPartner = partner()
	disabled.feedback_profile = disabled.feedback_profile.duplicate() as CombatFeedbackProfile
	disabled.feedback_profile.deflections_enabled = false
	for enemy: SparringPartner in [enabled, disabled]:
		enemy.state = Grunt.State.LUNGE
		var hit: Dictionary = Hit.make(5.0, Vector3.RIGHT)
		hit[Hit.DIRECTION] = Vector3.RIGHT
		hit[Hit.CONTACT_FAMILY] = &"hand"
		enemy.take_hit(hit)
	assert_eq(enabled.health, disabled.health)
	assert_eq(enabled.state, disabled.state)
	assert_eq(enabled._remaining, disabled._remaining)
	assert_eq(enabled._impulse, disabled._impulse)
	assert_gt(enabled._glance_remaining, 0.0)
	assert_eq(disabled._glance_remaining, 0.0)

func test_deflections_require_compatible_overlapping_attacks() -> void:
	assert_true(ContactChoreography.compatible(&"hand", &"hand", true))
	assert_false(ContactChoreography.compatible(&"kick", &"hand", true))
	assert_false(ContactChoreography.compatible(&"hand", &"hand", false))

func test_hit_materials_are_isolated_and_restore() -> void:
	var first: SparringPartner = partner()
	var second: SparringPartner = partner()
	var slot: String = "outer_robe" if first._renderer._slot_materials.has("outer_robe") else "Cloak"
	var first_material: StylizedMaterial = first._renderer._slot_materials[slot]
	var second_material: StylizedMaterial = second._renderer._slot_materials[slot]
	assert_ne(first_material, second_material)
	var original: Color = second_material.base_color
	first.take_hit(Hit.make(1.0))
	first._physics_process(0.01)
	assert_eq(second_material.base_color, original)
	assert_gt(first_material.emission_intensity, second_material.emission_intensity)
	first._physics_process(1.0)
	assert_eq(first_material.emission_intensity, second_material.emission_intensity)

func test_once_per_swing_contact_and_whiff_has_no_feedback() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	var enemy: SparringPartner = partner()
	enemy.position = Vector3(-0.15, 0, -0.4)
	var contacts: Array[Dictionary] = []
	player.confirmed_contact.connect(func(event: Dictionary) -> void: contacts.append(event))
	await get_tree().physics_frame
	await get_tree().physics_frame
	player.trigger_light_attack()
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	player._check_melee_hits()
	player._check_melee_hits()
	assert_eq(contacts.size(), 1)
	if not contacts.is_empty():
		assert_true((contacts[0]["position"] as Vector3).is_finite())
	player.taijutsu.cancel_all()
	player.state = PlayerController.State.MOVE
	enemy.position = Vector3(0, 0, 20)
	await get_tree().physics_frame
	player.trigger_light_attack()
	player.taijutsu.advance(player.taijutsu.current_move.startup + 0.001)
	assert_eq(contacts.size(), 1)

func test_target_hit_pose_and_stun_advance_on_the_same_actor_clock() -> void:
	var enemy: SparringPartner = partner()
	enemy.take_hit(Hit.make(1.0))
	enemy.feedback_profile.request_impact(enemy.time_scale_channel, CombatFeedbackProfile.Impact.HEAVY)
	var remaining: float = enemy._remaining
	enemy._physics_process(0.025)
	assert_eq(enemy.state, Grunt.State.HIT_STUN)
	assert_eq(enemy._animator.current_animation_name(), &"hit")
	assert_gt(enemy._remaining, remaining - 0.025)
	assert_lt(enemy._remaining, remaining)
	assert_almost_eq(enemy._animator._anim_player.current_animation_position, remaining - enemy._remaining, 0.001)
