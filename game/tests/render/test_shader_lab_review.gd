extends GutTest
## T-040: animation review mode in the shader lab, and its frame-pinned note files.

var _folder: String


func before_each() -> void:
	_folder = ProjectSettings.globalize_path("user://t040_notes_%d" % Time.get_ticks_usec())


func after_each() -> void:
	for f: String in DirAccess.get_files_at(_folder):
		DirAccess.remove_absolute(_folder.path_join(f))
	DirAccess.remove_absolute(_folder)


func test_note_book_round_trips_sorted_notes_and_removes_empty_files() -> void:
	var book := AnimationNoteBook.new(_folder)
	assert_eq(book.load_notes(&"light_1").size(), 0, "No file means no notes")
	book.add_note(&"light_1", 30, "contact: foot reads too low")
	book.add_note(&"light_1", 12, "back arm pulls further | behind")
	book.add_note(&"light_1", 20, "   ")
	var notes: Array[Dictionary] = AnimationNoteBook.new(_folder).load_notes(&"light_1")
	assert_eq(notes.size(), 2, "Blank notes are ignored")
	assert_eq(notes[0]["frame"], 12, "Sorted by frame")
	assert_eq(notes[0]["text"], "back arm pulls further / behind", "Pipes can't break the table")
	assert_almost_eq(float(notes[1]["time"]), 0.5, 0.001, "Time is frame / 60")
	var text: String = FileAccess.get_file_as_string(book.path_for(&"light_1"))
	assert_true(text.contains("| 30 | 0.500 | contact: foot reads too low |"), "Readable Markdown table")
	book.remove_note(&"light_1", 0)
	book.remove_note(&"light_1", 0)
	assert_false(FileAccess.file_exists(book.path_for(&"light_1")), "Last note removed deletes the file")


func test_review_mode_steps_frames_shows_ghosts_and_pins_notes() -> void:
	var inst: Node = (load("res://render/shader_lab.tscn") as PackedScene).instantiate()
	add_child_autofree(inst)
	var lab: ShaderLabController = inst.get_node("WorldViewport/LabWorld") as ShaderLabController
	var review: ShaderLabReview = lab.review()
	assert_not_null(review, "Lab builds the review mode")
	review.note_book = AnimationNoteBook.new(_folder)

	lab.set_review_active(true)
	assert_true(review.active, "Review mode on")
	review.select_clip(&"light_1")
	assert_eq(review.frame_count(), 45, "light_1 is 0.75 s at 60 fps")
	review.set_frame(10)
	review.step(1)
	assert_eq(review.current_frame(), 11, "Steps one frame")
	var player: AnimationPlayer = lab._anim_player
	assert_almost_eq(player.current_animation_position, 11.0 / 60.0, 0.001, "Model shows the reviewed frame")
	assert_eq(player.speed_scale, 0.0, "The lab's own playback is held")

	await wait_physics_frames(3)
	assert_eq(review.current_frame(), 11, "Paused review doesn't advance")

	var ghosts: Array[Node] = lab.model_turntable.find_children("OnionGhost*", "", false, false)
	assert_eq(ghosts.size(), 2 * review.onion_count, "Ghosts on each side")
	assert_true(ghosts.all(func(g: Node) -> bool: return (g as Node3D).visible), "Ghosts inside the clip are shown")
	review.set_onion(false)
	assert_false(ghosts.any(func(g: Node) -> bool: return (g as Node3D).visible), "Onion toggle hides them")

	review.add_note("hips drop more")
	assert_eq(AnimationNoteBook.new(_folder).load_notes(&"light_1")[0]["frame"], 11, "Note pinned to the current frame")

	lab.set_model_mode(ShaderLabController.ModelMode.FLUID_COMBAT)
	assert_false(review.active, "Leaving the Shinobi model ends review mode")
