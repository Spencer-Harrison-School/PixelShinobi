class_name DamageNumbers
extends Node3D
## Small, pixel-snapped damage numbers (T-064). Billboarded Label3Ds drawn inside the low-res
## world viewport, so the glyphs land on the same pixel grid as the scene. Each one pops up a
## few pixels, holds, then disappears. Behind CombatFeedbackProfile.damage_numbers_enabled.

@export var font_size: int = 9
## World meters per font pixel. At game zoom this keeps a digit about 6-7 internal pixels tall.
@export var label_pixel_size: float = 0.006
@export var lifetime: float = 0.55
## Rise in internal pixels over the first part of the lifetime.
@export var rise_pixels: float = 6.0
@export var rise_time: float = 0.18
@export var max_numbers: int = 8
@export var color: Color = Color(1.0, 0.97, 0.88)
@export var heavy_color: Color = Color(1.0, 0.82, 0.42)
@export var outline_color: Color = Color(0.035, 0.03, 0.045)

var _labels: Array[Label3D] = []
var _origins: Array[Vector3] = []
var _ages: Array[float] = []


func _ready() -> void:
	top_level = true


func spawn(at: Vector3, amount: float, heavy: bool = false) -> Label3D:
	if not at.is_finite() or not is_finite(amount) or amount <= 0.0:
		return null
	if _labels.size() >= maxi(1, max_numbers):
		_remove(0)
	var label := Label3D.new()
	label.text = str(roundi(amount))
	label.font_size = font_size
	label.pixel_size = label_pixel_size
	label.outline_size = 3
	label.modulate = heavy_color if heavy else color
	label.outline_modulate = outline_color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	label.render_priority = 20
	label.outline_render_priority = 19
	label.shaded = false
	label.double_sided = true
	add_child(label)
	_labels.append(label)
	_origins.append(at)
	_ages.append(0.0)
	_place(_labels.size() - 1)
	return label


func count() -> int:
	return _labels.size()


func clear() -> void:
	for label: Label3D in _labels:
		label.queue_free()
	_labels.clear()
	_origins.clear()
	_ages.clear()


func _process(delta: float) -> void:
	for i: int in range(_labels.size() - 1, -1, -1):
		_ages[i] += delta
		if _ages[i] >= lifetime:
			_remove(i)
		else:
			_place(i)


func _remove(i: int) -> void:
	_labels[i].queue_free()
	_labels.remove_at(i)
	_origins.remove_at(i)
	_ages.remove_at(i)


## Rise on an ease-out and snap to whole internal pixels along the camera's screen axes.
func _place(i: int) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d() if is_inside_tree() else null
	var pixel: float = _pixel_size(camera)
	var t: float = clampf(_ages[i] / maxf(rise_time, 0.001), 0.0, 1.0)
	var rise: float = rise_pixels * (1.0 - (1.0 - t) * (1.0 - t))
	var at: Vector3 = _origins[i]
	if camera == null or pixel <= 0.0:
		_labels[i].global_position = at + Vector3.UP * rise * 0.02
		return
	var basis: Basis = camera.global_basis
	var rel: Vector3 = at - camera.global_position
	var x: float = roundf(rel.dot(basis.x) / pixel) * pixel
	var y: float = (roundf(rel.dot(basis.y) / pixel) + roundf(rise)) * pixel
	var z: float = rel.dot(basis.z)
	_labels[i].global_position = camera.global_position + basis.x * x + basis.y * y + basis.z * z


static func _pixel_size(camera: Camera3D) -> float:
	if camera != null and camera.has_method("get_pixel_size") and camera.has_method("is_snap_enabled"):
		if bool(camera.call("is_snap_enabled")):
			return float(camera.call("get_pixel_size"))
	return 0.0
