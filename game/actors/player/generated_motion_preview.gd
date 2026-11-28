class_name GeneratedMotionPreview
extends SceneTree
## Offline Kimodo trajectories shown in the existing shader-lab stage.
## This is a reference mannequin, not retargeting or a shipped player animation.

var _stage: ShaderLabController
var _clips: Array = []
var _joint_names: Array = []
var _links: Array = []
var _joints: Array[MeshInstance3D] = []
var _bones: Array[MeshInstance3D] = []
var _clip_index: int = 0
var _time: float = 0.0
var _speed: float = 0.65
var _playing: bool = true
var _in_place: bool = true
var _scrub: HSlider
var _readout: Label
var _updating_ui: bool = false


func _initialize() -> void:
	call_deferred("_build_preview")


func _build_preview() -> void:
	var path: String = OS.get_environment("USERPROFILE").path_join("Tools/animation/outputs/live-preview.json")
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--motion-preview="):
			path = argument.trim_prefix("--motion-preview=")
	var content: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not content is Dictionary or content.get("format", 0) != 1:
		push_error("Missing or invalid motion preview JSON: " + path)
		quit(1)
		return
	_clips = content["clips"]
	_joint_names = content["joint_names"]
	_links = content["links"]
	if _clips.is_empty():
		quit(1)
		return
	var scene: PackedScene = load("res://render/shader_lab.tscn") as PackedScene
	var lab_root: Node = scene.instantiate()
	root.add_child(lab_root)
	current_scene = lab_root
	_stage = lab_root.get_node("WorldViewport/LabWorld") as ShaderLabController
	_stage.set_process(false)
	_stage.set_process_unhandled_input(true)
	_stage.ui_root.visible = false
	_stage._anim_player.stop()
	for child: Node in _stage.model_turntable.get_children():
		if child is Node3D:
			(child as Node3D).visible = false
	_stage._camera_jolt_enabled = false
	_stage.model_turntable.rotation.y = deg_to_rad(-45.0)
	var mannequin := Node3D.new()
	mannequin.name = "GeneratedReferenceMannequin"
	_stage.model_turntable.add_child(mannequin)
	for raw_name: Variant in _joint_names:
		var joint_name: String = str(raw_name)
		var node := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.10 if joint_name == "Head" else 0.04
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 12
		sphere.rings = 6
		node.mesh = sphere
		node.material_override = _make_material(joint_name)
		mannequin.add_child(node)
		_joints.append(node)
	for raw_link: Variant in _links:
		var link: Array = raw_link
		var name_a: String = str(_joint_names[int(link[0])])
		var node := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		var radius: float = 0.10 if name_a in ["Hips", "Spine2", "Chest"] else 0.047
		cylinder.top_radius = radius * 0.85
		cylinder.bottom_radius = radius
		cylinder.height = 1.0
		cylinder.radial_segments = 12
		node.mesh = cylinder
		node.material_override = _make_material(name_a)
		mannequin.add_child(node)
		_bones.append(node)
	_build_controls()
	DisplayServer.window_set_title("Pixel Mages | Kimodo motion review | reference mannequin")
	_draw_pose()
	print("KIMODO_PREVIEW_READY: ", _clips.size(), " clips; reference mannequin")


func _make_material(joint_name: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.72, 0.81, 0.84)
	if joint_name.begins_with("Left"):
		material.albedo_color = Color(0.23, 0.66, 0.82)
	elif joint_name.begins_with("Right"):
		material.albedo_color = Color(0.91, 0.48, 0.22)
	material.roughness = 0.8
	return material


func _build_controls() -> void:
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	panel.custom_minimum_size = Vector2(310, 0)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	var title := Label.new()
	title.text = "KIMODO · MOTION REVIEW"
	box.add_child(title)
	var note := Label.new()
	note.text = "Reference mannequin · not the mage rig\nBlue: left   /   Orange: right\nCapture-guided root; generated body pose"
	note.add_theme_font_size_override("font_size", 13)
	box.add_child(note)
	var selector := OptionButton.new()
	for clip: Variant in _clips:
		selector.add_item(str(clip["name"]))
	selector.item_selected.connect(func(index: int) -> void:
		_clip_index = index
		_time = 0.0
		_draw_pose()
	)
	box.add_child(selector)
	var play := Button.new()
	play.text = "Pause"
	play.pressed.connect(func() -> void:
		_playing = not _playing
		play.text = "Pause" if _playing else "Play"
	)
	box.add_child(play)
	var speed_label := Label.new()
	speed_label.text = "Speed: 0.65x"
	box.add_child(speed_label)
	var speed := HSlider.new()
	speed.min_value = 0.1
	speed.max_value = 1.5
	speed.step = 0.05
	speed.value = _speed
	speed.value_changed.connect(func(value: float) -> void:
		_speed = value
		speed_label.text = "Speed: %.2fx" % value
	)
	box.add_child(speed)
	_scrub = HSlider.new()
	_scrub.min_value = 0.0
	_scrub.max_value = 1.0
	_scrub.step = 0.001
	_scrub.value_changed.connect(func(value: float) -> void:
		if not _updating_ui:
			_time = value * _duration()
			_draw_pose()
	)
	box.add_child(_scrub)
	_readout = Label.new()
	box.add_child(_readout)
	var in_place := CheckBox.new()
	in_place.text = "Preview in place"
	in_place.button_pressed = true
	in_place.toggled.connect(func(enabled: bool) -> void:
		_in_place = enabled
		_draw_pose()
	)
	box.add_child(in_place)
	var help := Label.new()
	help.text = "Drag stage: orbit · Wheel: zoom\nLooping review clips; endpoints may jump."
	help.add_theme_font_size_override("font_size", 13)
	box.add_child(help)


func _duration() -> float:
	var clip: Dictionary = _clips[_clip_index]
	return float((clip["positions"] as Array).size() - 1) / float(clip["fps"])


func _process(delta: float) -> bool:
	if _stage == null or _clips.is_empty():
		return false
	if _playing:
		_time = fmod(_time + delta * _speed, _duration())
	_draw_pose()
	return false


func _point(raw: Array) -> Vector3:
	return Vector3(float(raw[0]), float(raw[1]), float(raw[2]))


func _draw_pose() -> void:
	var clip: Dictionary = _clips[_clip_index]
	var frames: Array = clip["positions"]
	var frame: float = clampf(_time * float(clip["fps"]), 0.0, float(frames.size() - 1))
	var first: int = int(floor(frame))
	var second: int = mini(first + 1, frames.size() - 1)
	var alpha: float = frame - float(first)
	var points: Array[Vector3] = []
	var root_offset: Vector3 = _point(frames[first][0]).lerp(_point(frames[second][0]), alpha)
	root_offset.y = 0.0
	if not _in_place:
		root_offset = _point(frames[0][0])
		root_offset.y = 0.0
	for index: int in range(_joints.size()):
		var position: Vector3 = _point(frames[first][index]).lerp(_point(frames[second][index]), alpha) - root_offset
		_joints[index].position = position
		points.append(position)
	for index: int in range(_links.size()):
		var link: Array = _links[index]
		var a: Vector3 = points[int(link[0])]
		var b: Vector3 = points[int(link[1])]
		var direction: Vector3 = b - a
		_bones[index].position = (a + b) * 0.5
		_bones[index].quaternion = Quaternion(Vector3.UP, direction.normalized())
		_bones[index].scale = Vector3(1.0, direction.length(), 1.0)
	if _scrub != null:
		_updating_ui = true
		_scrub.value = _time / _duration()
		_updating_ui = false
		_readout.text = "Frame %d / %d  ·  %.2f s" % [first + 1, frames.size(), _time]
