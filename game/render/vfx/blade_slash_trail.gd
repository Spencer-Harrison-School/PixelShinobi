class_name BladeSlashTrail
extends MeshInstance3D
## A short world-space ribbon sampled from a real blade tip. Presentation only.

var lifetime: float = 0.14
var width: float = 0.35
var _tips: Array[Vector3] = []
var _roots: Array[Vector3] = []
var _ages: Array[float] = []
var _ribbon: ImmediateMesh = ImmediateMesh.new()


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	mesh = _ribbon
	var material := ShaderMaterial.new()
	material.shader = preload("res://render/shaders/blade_ink_trail.gdshader")
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED


func clear() -> void:
	_tips.clear()
	_roots.clear()
	_ages.clear()
	_ribbon.clear_surfaces()


func sample(tip: Vector3, root: Vector3, delta: float, emitting: bool) -> void:
	for index: int in range(_ages.size() - 1, -1, -1):
		_ages[index] += delta
		if _ages[index] >= lifetime:
			_tips.remove_at(index)
			_roots.remove_at(index)
			_ages.remove_at(index)
	if emitting and (_tips.is_empty() or tip.distance_squared_to(_tips.back()) > 0.000001):
		_tips.append(tip)
		_roots.append(tip + (root - tip).normalized() * minf(width, tip.distance_to(root)))
		_ages.append(0.0)
	_ribbon.clear_surfaces()
	if _tips.size() < 2:
		return
	_ribbon.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for index: int in _tips.size():
		var taper: float = clampf(1.0 - _ages[index] / maxf(lifetime, 0.001), 0.0, 1.0)
		_ribbon.surface_set_uv(Vector2(0, 0))
		_ribbon.surface_add_vertex(_tips[index])
		_ribbon.surface_set_uv(Vector2(1, 0))
		_ribbon.surface_add_vertex(_tips[index].lerp(_roots[index], taper))
	_ribbon.surface_end()
