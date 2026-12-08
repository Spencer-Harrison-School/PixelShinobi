extends GutTest

const CAPSULE: PackedScene = preload("res://actors/enemies/grunt.tscn")
const RIG: PackedScene = preload("res://actors/enemies/sparring_partner.tscn")
const DEFINITION: EnemyDef = preload("res://data/enemies/grunt.tres")
const PROFILE: EnemyTelegraphProfile = preload("res://data/enemies/telegraph_profile.tres")
const TICK: float = 1.0 / 60.0

class Target extends Node3D:
	var hits: Array[Dictionary] = []
	func take_hit(hit: Dictionary) -> void:
		hits.append(hit)

var world: Node3D
var target: Target


func before_each() -> void:
	world = Node3D.new()
	add_child_autofree(world)
	target = Target.new()
	target.position = Vector3(0, 0, 0.7)
	world.add_child(target)


func _enemy(rigged: bool = false) -> Grunt:
	var enemy: Grunt = (RIG if rigged else CAPSULE).instantiate() as Grunt
	enemy.definition = DEFINITION.duplicate() as EnemyDef
	enemy.definition.max_health = 1000.0
	enemy.profile = enemy.profile.duplicate() as GruntProfile
	enemy.profile.gravity = 0.0
	enemy.target = target
	world.add_child(enemy)
	enemy.set_physics_process(false)
	return enemy


func _begin(enemy: Grunt) -> void:
	enemy._physics_process(TICK)
	assert_eq(enemy.state, Grunt.State.WINDUP)
	assert_almost_eq(enemy._remaining, enemy.definition.telegraph_time, 0.0001)


func test_current_player_moves_can_interrupt_every_authored_enemy_windup() -> void:
	var moves: Array[TaijutsuMove] = []
	for style: TaijutsuStyle in RunPicker.STYLES:
		moves.append_array(style.moves)
	for id: StringName in RunPicker.TOOL_IDS:
		var tool: NinjaToolDef = NinjaToolDef.find(id)
		moves.append(tool.link_move)
		moves.append(tool.b_move)
	var enemy_count: int = 0
	for file: String in DirAccess.get_files_at("res://data/enemies"):
		if not file.ends_with(".tres"):
			continue
		var enemy: EnemyDef = load("res://data/enemies/" + file) as EnemyDef
		if enemy == null:
			continue
		enemy_count += 1
		for move: TaijutsuMove in moves:
			assert_lt(move.startup, enemy.telegraph_time, "%s must start before %s's wind-up ends" % [move.id, enemy.id])
	assert_gt(enemy_count, 0)
	assert_eq(moves.size(), 9, "the Gentle Palm chain and all three playable tools are checked")


func test_all_intents_have_distinct_loaded_silhouettes_and_cues() -> void:
	assert_eq(PROFILE.poses.size(), EnemyDef.AttackIntent.size())
	var signatures: Array[Vector3] = []
	for pose: EnemyAttackPose in PROFILE.poses:
		var sample: Dictionary = pose.sample(EnemyAttackPose.Phase.WINDUP, 0.5)
		assert_not_null(pose.cue)
		assert_gt(pose.cue.get_length(), 0.1)
		assert_gt((sample["rotation"] as Vector3).length(), 0.1)
		assert_does_not_have(signatures, sample["rotation"], "each intent has its own anticipation")
		signatures.append(sample["rotation"])
		assert_gt(pose.windup_left_arm.distance_to(pose.windup_right_arm), 40.0)


func test_threat_hierarchy_gets_louder_deeper_and_more_committed() -> void:
	for tier: int in range(1, EnemyDef.Threat.size()):
		assert_gt(PROFILE.cue_volume_db[tier], PROFILE.cue_volume_db[tier - 1])
		assert_lt(PROFILE.cue_pitch[tier], PROFILE.cue_pitch[tier - 1])
		assert_gt(PROFILE.pose_strength[tier], PROFILE.pose_strength[tier - 1])
	assert_gte(PROFILE.cue_volume_db[EnemyDef.Threat.BOSS] - PROFILE.cue_volume_db[EnemyDef.Threat.MINOR], 12.0)


func test_chakra_gathering_has_its_own_sound_and_per_attack_overrides_work() -> void:
	var definition: EnemyDef = DEFINITION.duplicate() as EnemyDef
	assert_eq(PROFILE.cue_for(definition), definition.attack_cue)
	definition.gathers_chakra = true
	assert_eq(PROFILE.cue_for(definition), PROFILE.chakra_cue)
	assert_ne(PROFILE.cue_for(definition), definition.attack_cue)
	definition.chakra_gather_cue = PROFILE.poses[EnemyDef.AttackIntent.AREA].cue
	assert_eq(PROFILE.cue_for(definition), definition.chakra_gather_cue)


func test_cue_starts_once_at_windup_and_also_plays_when_enemy_is_hidden() -> void:
	var enemy: Grunt = _enemy()
	enemy.hide()
	watch_signals(enemy.telegraph)
	_begin(enemy)
	assert_true(enemy.telegraph.audio.playing)
	var cue: Array = get_signal_parameters(enemy.telegraph, "cue_started")
	assert_eq(cue[0], enemy.definition.attack_cue)
	assert_almost_eq(cue[1], -16.0, 0.001)
	assert_almost_eq(cue[2], 1.1, 0.001)
	enemy._physics_process(0.1)
	enemy._physics_process(0.1)
	assert_signal_emit_count(enemy.telegraph, "cue_started", 1)
	assert_eq(target.hits.size(), 0, "sound warns before any active contact")
	assert_gt(enemy.telegraph.audio.max_distance, 20.0, "warning can carry beyond the visible arena framing")


func test_pose_reads_without_color_and_hit_stop_keeps_phase_frozen() -> void:
	var enemy: Grunt = _enemy()
	enemy.telegraph_profile = enemy.telegraph_profile.duplicate() as EnemyTelegraphProfile
	enemy.telegraph.profile = enemy.telegraph_profile
	enemy.telegraph_profile.color_enabled = false
	_begin(enemy)
	assert_eq(enemy._material.base_color, enemy.profile.body_color)
	assert_lt(enemy.visual.position.y, -0.1)
	assert_lt(enemy.visual.rotation.x, -0.3)
	var pose: Transform3D = enemy.visual.transform
	var remaining: float = enemy._remaining
	enemy._step_ai(0.5, 0.0)
	assert_eq(enemy.visual.transform, pose)
	assert_eq(enemy._remaining, remaining)


func test_interrupt_cancels_the_cue_and_pending_attack() -> void:
	var enemy: Grunt = _enemy()
	_begin(enemy)
	var hit: Dictionary = Hit.make(1.0)
	hit[Hit.REACTION] = Hit.Reaction.STUN
	enemy.take_hit(hit)
	assert_eq(enemy.state, Grunt.State.HIT_STUN)
	assert_false(enemy.telegraph.audio.playing)
	assert_eq(enemy.attack_phase(), EnemyAttackPose.Phase.NONE)
	enemy.set_ai_enabled(false)
	enemy._physics_process(1.0)
	assert_eq(target.hits.size(), 0)


func test_interrupt_removes_capsule_attack_arm_pose() -> void:
	var enemy: Grunt = _enemy()
	_begin(enemy)
	var arm: Node3D = enemy.telegraph._arms[1]
	var attack_rotation: Vector3 = arm.rotation
	var hit: Dictionary = Hit.make(1.0)
	hit[Hit.REACTION] = Hit.Reaction.STAGGER
	enemy.take_hit(hit)
	var guard: Dictionary = enemy.telegraph.pose(EnemyAttackPose.Phase.NONE, 0.0)
	assert_ne(arm.rotation, attack_rotation)
	assert_almost_eq(arm.rotation, guard["right_arm"], Vector3.ONE * 0.001)


func test_first_active_frame_already_uses_contact_pose() -> void:
	for pose: EnemyAttackPose in PROFILE.poses:
		var sample: Dictionary = pose.sample(EnemyAttackPose.Phase.ACTIVE, 0.0)
		assert_eq(sample["position"], pose.contact_position)
		assert_eq(sample["right_arm"], pose.contact_right_arm * (PI / 180.0))


func test_resisted_hit_does_not_cancel_or_repeat_warning() -> void:
	var enemy: Grunt = _enemy()
	enemy.definition.reaction_resistance = EnemyDef.ReactionResistance.ELITE
	watch_signals(enemy.telegraph)
	_begin(enemy)
	var hit: Dictionary = Hit.make(1.0)
	hit[Hit.REACTION] = Hit.Reaction.STUN
	enemy.take_hit(hit)
	assert_eq(enemy.state, Grunt.State.WINDUP)
	assert_true(enemy.telegraph.audio.playing)
	assert_signal_emit_count(enemy.telegraph, "cue_started", 1)


func test_death_and_ai_cancellation_stop_warning_immediately() -> void:
	var enemy: Grunt = _enemy()
	_begin(enemy)
	enemy.set_ai_enabled(false)
	assert_false(enemy.telegraph.audio.playing)
	assert_eq(enemy.attack_phase(), EnemyAttackPose.Phase.NONE)
	enemy.set_ai_enabled(true)
	_begin(enemy)
	enemy.take_hit(Hit.make(10000.0))
	assert_eq(enemy.state, Grunt.State.DEAD)
	assert_false(enemy.telegraph.audio.playing)


func test_attack_facing_stays_committed_while_target_moves() -> void:
	var enemy: Grunt = _enemy()
	_begin(enemy)
	var direction: Vector3 = enemy._direction
	target.position = Vector3(2, 0, 0)
	enemy._physics_process(0.2)
	assert_eq(enemy._direction, direction)
	assert_almost_eq(enemy.global_basis.z, direction, Vector3.ONE * 0.001)


func test_recovery_visibly_overextends_then_reguards_and_stays_punishable() -> void:
	var enemy: Grunt = _enemy()
	_begin(enemy)
	enemy._remaining = 0.0
	enemy._physics_process(TICK)
	assert_eq(enemy.state, Grunt.State.LUNGE)
	enemy._remaining = 0.0
	enemy._physics_process(TICK)
	assert_eq(enemy.state, Grunt.State.RECOVER)
	assert_eq(enemy.attack_phase(), EnemyAttackPose.Phase.RECOVERY)
	var start: Transform3D = enemy.visual.transform
	enemy._physics_process(0.2)
	var follow: Transform3D = enemy.visual.transform
	assert_ne(start, follow, "follow-through keeps moving")
	assert_gt(enemy.visual.rotation.x, 0.3, "overextension remains readable")
	enemy._physics_process(0.4)
	assert_ne(enemy.visual.transform, follow, "slow return to guard continues through recovery")
	assert_eq(enemy.state, Grunt.State.RECOVER)
	enemy.take_hit(Hit.make(1.0))
	assert_eq(enemy.state, Grunt.State.HIT_STUN, "recovery can be punished")


func test_rig_layer_does_not_accumulate_when_sampling_the_same_frame() -> void:
	var enemy: SparringPartner = _enemy(true) as SparringPartner
	_begin(enemy)
	enemy._remaining = 0.3
	enemy._physics_process(0.0)
	var skeleton: Skeleton3D = enemy._animator._skeleton
	var bone: int = skeleton.find_bone("UpperArm_R")
	var rotation: Quaternion = skeleton.get_bone_pose_rotation(bone)
	for index: int in 20:
		enemy._physics_process(0.0)
	assert_almost_eq(absf(rotation.dot(skeleton.get_bone_pose_rotation(bone))), 1.0, 0.0001)
	assert_almost_eq(enemy._attack_elapsed, 0.3, 0.0001)


func test_rank_hooks_are_neutral_and_current_ai_leaves_them_inactive() -> void:
	var enemy: Grunt = _enemy()
	assert_eq(enemy.definition.rank_feint_chance, 0.0)
	assert_eq(enemy.definition.rank_windup_delay, 0.0)
	assert_eq(enemy.definition.rank_timing_variation, 0.0)
	assert_eq(enemy.definition.rank_recovery_scale, 1.0)
	enemy.definition.rank_feint_chance = 1.0
	enemy.definition.rank_windup_delay = 2.0
	enemy.definition.rank_timing_variation = 0.5
	enemy.definition.rank_recovery_scale = 0.2
	_begin(enemy)
	assert_eq(enemy._remaining, DEFINITION.telegraph_time)


func _freeze(node: Node) -> void:
	node.set_process(false)
	node.set_physics_process(false)
	for child: Node in node.get_children():
		_freeze(child)


func test_shader_lab_sparring_ai_uses_live_telegraphs() -> void:
	var scene: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	var lab: ShaderLabController = scene.get_node("WorldViewport/LabWorld") as ShaderLabController
	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	_freeze(scene)
	var preview: ShaderLabCombatPreview = lab._combat_preview
	preview.set_live_controls(false)
	preview.target_attacks = true
	preview.target.state = Grunt.State.APPROACH
	preview._physics_process(TICK)
	assert_eq(preview.target.state, Grunt.State.WINDUP)
	assert_true(preview.target.telegraph.audio.playing)
	assert_lt(preview.target.visual.position.y, -0.1)
	assert_eq(preview.target._animator.current_animation_name(), &"gp_opening_palm")


func test_arena_wave_uses_telegraph_presentation_and_warning() -> void:
	var scene: Node = (load("res://rooms/arena_main.tscn") as PackedScene).instantiate()
	add_child_autofree(scene)
	_freeze(scene)
	var room: ArenaMainController = scene.get_node("WorldViewport/ArenaWorld") as ArenaMainController
	room.encounter_director.start()
	_freeze(room.encounter_director)
	var enemy: Grunt = room.encounter_director.get_child(0) as Grunt
	assert_not_null(enemy)
	if enemy == null:
		return
	enemy.global_position = room.player.global_position + Vector3(0, 0, 1.5)
	enemy.state = Grunt.State.APPROACH
	_begin(enemy)
	assert_true(enemy is SparringPartner, "the live arena uses the rigged enemy")
	assert_true(enemy.telegraph.audio.playing)
	assert_lt(enemy.visual.rotation.x, -0.3)
