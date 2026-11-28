class_name AnimationNoteBook
extends RefCounted
## Frame-pinned review notes for animation clips (T-040). One Markdown file per clip in
## `docs/animation_notes/`, with a table the agent reads as exact instructions: clip, frame,
## time and the note. Written by the shader lab's review mode; also fine to edit by hand.

const FPS: float = 60.0

## Folder the note files live in, as an absolute path.
var folder: String


func _init(folder_path: String = "") -> void:
	folder = folder_path if not folder_path.is_empty() else default_folder()


static func default_folder() -> String:
	return ProjectSettings.globalize_path("res://").path_join("../docs/animation_notes").simplify_path()


func path_for(clip: StringName) -> String:
	return folder.path_join("%s.md" % String(clip).validate_filename())


## The clip's notes, sorted by frame. Each is {frame: int, time: float, text: String}.
func load_notes(clip: StringName) -> Array[Dictionary]:
	var notes: Array[Dictionary] = []
	var file := FileAccess.open(path_for(clip), FileAccess.READ)
	if file == null:
		return notes
	while not file.eof_reached():
		var line: String = file.get_line().strip_edges()
		if not line.begins_with("|") or line.begins_with("|---") or line.begins_with("| Frame"):
			continue
		var cells: PackedStringArray = line.trim_prefix("|").trim_suffix("|").split("|")
		if cells.size() < 3 or not cells[0].strip_edges().is_valid_int():
			continue
		var text: String = "|".join(cells.slice(2)).strip_edges()
		notes.append({"frame": cells[0].strip_edges().to_int(), "time": cells[1].strip_edges().to_float(), "text": text})
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["frame"] < b["frame"])
	return notes


func add_note(clip: StringName, frame: int, text: String) -> Array[Dictionary]:
	var notes: Array[Dictionary] = load_notes(clip)
	var clean: String = text.strip_edges().replace("\n", " ").replace("|", "/")
	if clean.is_empty():
		return notes
	notes.append({"frame": frame, "time": frame / FPS, "text": clean})
	notes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["frame"] < b["frame"])
	save_notes(clip, notes)
	return notes


func remove_note(clip: StringName, index: int) -> Array[Dictionary]:
	var notes: Array[Dictionary] = load_notes(clip)
	if index >= 0 and index < notes.size():
		notes.remove_at(index)
		save_notes(clip, notes)
	return notes


func save_notes(clip: StringName, notes: Array[Dictionary]) -> Error:
	if notes.is_empty():
		if FileAccess.file_exists(path_for(clip)):
			return DirAccess.remove_absolute(path_for(clip))
		return OK
	var err: Error = DirAccess.make_dir_recursive_absolute(folder)
	if err != OK:
		return err
	var file := FileAccess.open(path_for(clip), FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_line("# Review notes: `%s`" % clip)
	file.store_line("")
	file.store_line("Pinned to frames of the clip at %d fps, from the shader lab's review mode." % int(FPS))
	file.store_line("")
	file.store_line("| Frame | Time (s) | Note |")
	file.store_line("|---|---|---|")
	for note: Dictionary in notes:
		file.store_line("| %d | %.3f | %s |" % [note["frame"], note["time"], note["text"]])
	return OK
