class_name ShaderHotReloader
extends Node
## Polls one or more .gdshader files on disk and hot-reloads their Shader.code live
## into bound ShaderMaterials without restarting Godot, preserving uniform overrides.

signal shader_reloaded(res_path: String, shader: Shader, timestamp: String)
signal shader_reload_failed(res_path: String, reason: String)
signal lab_files_changed(shader_paths: PackedStringArray)

@export var poll_interval_seconds: float = 0.20
@export var lab_directory: String = "res://render/shaders/lab"

var _poll_accum: float = 0.0
var _watched: Dictionary = {} # res_path -> {abs_path, mtime, content_hash, shader, materials: Array[ShaderMaterial]}
var _known_lab_files: PackedStringArray = PackedStringArray()


func _ready() -> void:
	_known_lab_files = discover_lab_shaders()


func _process(delta: float) -> void:
	_poll_accum += delta
	if _poll_accum < poll_interval_seconds:
		return
	_poll_accum = 0.0
	check_for_changes()


func discover_lab_shaders() -> PackedStringArray:
	var found := PackedStringArray()
	var abs_dir: String = ProjectSettings.globalize_path(lab_directory)
	var dir: DirAccess = DirAccess.open(abs_dir)
	if dir == null:
		return found
	dir.list_dir_begin()
	var fname: String = dir.get_next()
	while not fname.is_empty():
		if not dir.current_is_dir() and fname.ends_with(".gdshader"):
			found.append(lab_directory.path_join(fname))
		fname = dir.get_next()
	dir.list_dir_end()
	found.sort()
	return found


func watch_shader(res_path: String, target_material: ShaderMaterial = null) -> Shader:
	var abs_path: String = _to_abs_path(res_path)
	if not _watched.has(res_path):
		var sh := Shader.new()
		var src: String = _read_text_file(abs_path)
		if not src.is_empty():
			sh.code = src
		_watched[res_path] = {
			"abs_path": abs_path,
			"mtime": FileAccess.get_modified_time(abs_path) if FileAccess.file_exists(abs_path) else 0,
			"content_hash": src.hash(),
			"shader": sh,
			"materials": [] as Array[ShaderMaterial],
		}

	var entry: Dictionary = _watched[res_path] as Dictionary
	var sh_obj: Shader = entry["shader"] as Shader
	if target_material != null:
		var mats: Array = entry["materials"] as Array
		if not mats.has(target_material):
			mats.append(target_material)
		target_material.shader = sh_obj
	return sh_obj


func bind_material(res_path: String, target_material: ShaderMaterial) -> Shader:
	return watch_shader(res_path, target_material)


func unbind_material(target_material: ShaderMaterial) -> void:
	if target_material == null:
		return
	for key: Variant in _watched.keys():
		var entry: Dictionary = _watched[key] as Dictionary
		var mats: Array = entry["materials"] as Array
		mats.erase(target_material)


func get_shader(res_path: String) -> Shader:
	if _watched.has(res_path):
		return (_watched[res_path] as Dictionary)["shader"] as Shader
	return watch_shader(res_path)


func force_reload(res_path: String) -> bool:
	if not _watched.has(res_path):
		watch_shader(res_path)
	return _reload_entry(res_path, true)


func force_reload_all() -> void:
	for key: Variant in _watched.keys():
		_reload_entry(String(key), true)


func check_for_changes() -> void:
	# 1. Check if new .gdshader files were added/removed in the lab folder.
	var current_files: PackedStringArray = discover_lab_shaders()
	if current_files != _known_lab_files:
		_known_lab_files = current_files
		lab_files_changed.emit(current_files)

	# 2. Poll every watched file for mtime or content changes.
	for key: Variant in _watched.keys():
		_reload_entry(String(key), false)


func _reload_entry(res_path: String, force: bool) -> bool:
	var entry: Dictionary = _watched[res_path] as Dictionary
	var abs_path: String = String(entry["abs_path"])
	if not FileAccess.file_exists(abs_path):
		if force:
			shader_reload_failed.emit(res_path, "File not found: %s" % abs_path)
		return false

	var mtime: int = FileAccess.get_modified_time(abs_path)
	var src: String = _read_text_file(abs_path)
	if src.is_empty():
		# Editor/save might still be flushing; wait for next poll.
		return false

	var new_hash: int = src.hash()
	if not force and mtime == int(entry["mtime"]) and new_hash == int(entry["content_hash"]):
		return false

	var sh: Shader = entry["shader"] as Shader
	if sh == null:
		sh = Shader.new()
		entry["shader"] = sh

	sh.code = src
	entry["mtime"] = mtime
	entry["content_hash"] = new_hash

	# Re-assign shader on bound materials cleanly so Godot updates uniforms immediately.
	var mats: Array = entry["materials"] as Array
	var alive_mats: Array[ShaderMaterial] = []
	for mat_var: Variant in mats:
		var mat: ShaderMaterial = mat_var as ShaderMaterial
		if mat != null:
			mat.shader = sh
			alive_mats.append(mat)
	entry["materials"] = alive_mats

	var time_dict: Dictionary = Time.get_time_dict_from_system()
	var ts: String = "%02d:%02d:%02d" % [int(time_dict["hour"]), int(time_dict["minute"]), int(time_dict["second"])]
	shader_reloaded.emit(res_path, sh, ts)
	return true


func _to_abs_path(res_path: String) -> String:
	if res_path.begins_with("res://") or res_path.begins_with("user://"):
		return ProjectSettings.globalize_path(res_path)
	return res_path


func _read_text_file(abs_path: String) -> String:
	if not FileAccess.file_exists(abs_path):
		return ""
	return FileAccess.get_file_as_string(abs_path)
