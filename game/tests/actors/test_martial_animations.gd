extends GutTest
const PLAYER: PackedScene = preload("res://actors/player/player.tscn")

func test_both_libraries_have_complete_valid_authored_clips() -> void:
	var player: PlayerController = PLAYER.instantiate() as PlayerController
	player.enable_player_input = false
	add_child_autofree(player)
	for path: String in ["wind_step", "wing_chun"]:
		var style: TaijutsuStyle = load("res://data/taijutsu/%s.tres" % path) as TaijutsuStyle
		assert_eq(style.validation_errors().size(), 0, str(style.validation_errors()))
		assert_eq(style.moves.size(), 12)
		var lights: int = 0
		for move: TaijutsuMove in style.moves:
			if move.input == TaijutsuStyle.ComboInput.LIGHT:
				lights += 1
			assert_true(player.animator.has_clip(move.animation), String(move.animation))
			player.animator.play_move(move)
			for fraction: float in [0.0, 0.2, 0.35, 0.5, 0.8, 1.0]:
				player.animator.sync_move(move, fraction * move.total_time(), 1.0 / 60.0)
				var skeleton: Skeleton3D = player.animator._skeleton
				for bone: int in skeleton.get_bone_count():
					assert_true(skeleton.get_bone_global_pose(bone).is_finite())
		assert_eq(lights, 8)

func test_every_compatible_transition_can_chain_without_a_missing_clip() -> void:
	for path: String in ["wind_step", "wing_chun"]:
		var style: TaijutsuStyle = load("res://data/taijutsu/%s.tres" % path) as TaijutsuStyle
		for previous: TaijutsuMove in style.moves:
			for kind: int in [0, 1]:
				var next: TaijutsuMove = TaijutsuSelector.choose(style, kind as TaijutsuStyle.ComboInput, previous.exit_stance)
				assert_not_null(next)
				assert_true(next.entry_stances.has(previous.exit_stance))
