class_name MocapReferenceOverlay
extends MeshInstance3D
## T-045: draws the captured performer's skeleton (green) over the Shinobi in review mode. Red
## lines join each captured joint to the model's matching joint, so you can see where the
## model's body doesn't do what a real fighter's does. The data is
## res://render/mocap_reference/<clip>.json, written per output frame by
## art/characters/shinobi/mocap/body_gap.py. Only the mocap clips have it.
##
## Motion capture: ACCAD Open Motion Project, The Ohio State University, CC BY 3.0.

const FOLDER := "res://render/mocap_reference"
const CAPTURE_COLOR := Color(0.3, 1.0, 0.55)
const GAP_COLOR := Color(1.0, 0.3, 0.35)
const TICK := 0.022

## The model's skeleton, for the red gap lines. Without it only the capture is drawn.
var model_skeleton: Skeleton3D
var data: Dictionary = {}

var _immediate := ImmediateMesh.new()


func _init() -> void:
	name = "MocapReferenceOverlay"
	mesh = _immediate
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.no_depth_test = true
	mat.render_priority = 10
	material_override = mat


static func path_for(clip: StringName) -> String:
	return FOLDER.path_join(String(clip) + ".json")


static func has_reference(clip: StringName) -> bool:
	return FileAccess.file_exists(path_for(clip))


## Loads the clip's capture; false (and nothing drawn) when the clip has none.
func load_clip(clip: StringName) -> bool:
	data = {}
	_immediate.clear_surfaces()
	if has_reference(clip):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path_for(clip)))
		if parsed is Dictionary:
			data = parsed
	return not data.is_empty()


func has_data() -> bool:
	return not data.is_empty()


func frame_count() -> int:
	return (data.get("frames", []) as Array).size()


## Captured joint positions at a frame, in this node's space (the model's space).
func joints(frame: int) -> Dictionary:
	var out: Dictionary = {}
	if data.is_empty():
		return out
	var frames: Array = data["frames"]
	var raw: Dictionary = (frames[clampi(frame, 0, frames.size() - 1)] as Dictionary)["joints"]
	for key: String in raw:
		var p: Array = raw[key]
		out[key] = Vector3(p[0], p[1], p[2])
	return out


## The capture's per-frame readings: shoulder girdle travel (cm), forearm twist (degrees, or null
## when the arm is too straight to tell), heel lift (cm) and hips-to-ribcage twist (degrees).
func gaps(frame: int) -> Dictionary:
	if data.is_empty():
		return {}
	var frames: Array = data["frames"]
	return (frames[clampi(frame, 0, frames.size() - 1)] as Dictionary)["gaps"]


## Where the model's joint is for each captured joint that has a match, in this node's space.
func model_joints() -> Dictionary:
	var out: Dictionary = {}
	if model_skeleton == null or data.is_empty():
		return out
	var into_overlay: Transform3D = global_transform.affine_inverse() * model_skeleton.global_transform
	var bones: Dictionary = data["rig_bones"]
	for key: String in bones:
		var bone: int = model_skeleton.find_bone(String(bones[key]))
		if bone >= 0:
			out[key] = into_overlay * model_skeleton.get_bone_global_pose(bone).origin
	return out


func show_frame(frame: int) -> void:
	_immediate.clear_surfaces()
	if data.is_empty() or not visible:
		return
	var captured: Dictionary = joints(frame)
	_immediate.surface_begin(Mesh.PRIMITIVE_LINES)
	for line: Array in data["lines"]:
		_line(captured[line[0]], captured[line[1]], CAPTURE_COLOR)
	for key: String in captured:
		var p: Vector3 = captured[key]
		for axis: Vector3 in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
			_line(p - axis * TICK, p + axis * TICK, CAPTURE_COLOR)
	var model: Dictionary = model_joints()
	for key: String in model:
		if captured.has(key):
			_line(model[key], captured[key], GAP_COLOR)
	_immediate.surface_end()


func _line(a: Vector3, b: Vector3, color: Color) -> void:
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(a)
	_immediate.surface_set_color(color)
	_immediate.surface_add_vertex(b)
