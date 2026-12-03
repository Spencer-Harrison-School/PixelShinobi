class_name SoftCelCourtyard
extends Node3D
## Shared visual dressing for the existing Lab and arena. Gameplay collision stays with the room.

@export var courtyard_size: Vector2 = Vector2(24.0, 18.0)
@export var tile_size: float = 2.0
@export var timber_color: Color = Color("49392f")
@export var paper_color: Color = Color("e8dcc2")
@export var stone_color: Color = Color("737986")
@export var moss_color: Color = Color("526b50")
@export var roof_color: Color = Color("303d50")

var _profile: VisualStyleProfile
var _legacy_visuals: Array[Node3D] = []
var _legacy_visibility: Array[bool] = []
var _materials: Array[StylizedMaterial] = []


func setup(profile: VisualStyleProfile, legacy_visuals: Array[Node3D]) -> void:
	_profile = profile
	_legacy_visuals = legacy_visuals
	for node: Node3D in _legacy_visuals:
		_legacy_visibility.append(node.visible)
	_profile.changed.connect(_apply_profile)


func _ready() -> void:
	var stone: StylizedMaterial = _material(stone_color)
	var pale_stone: StylizedMaterial = _material(stone_color.lightened(0.035))
	var wood: StylizedMaterial = _material(timber_color)
	var paper: StylizedMaterial = _material(paper_color)
	var roof: StylizedMaterial = _material(roof_color)
	var moss: StylizedMaterial = _material(moss_color)
	var columns: int = int(courtyard_size.x / tile_size)
	var rows: int = int(courtyard_size.y / tile_size)
	for x: int in range(columns):
		for z: int in range(rows):
			var tile: StylizedMaterial = pale_stone if (x * 7 + z * 3) % 5 == 0 else stone
			_box(Vector3(tile_size - 0.008, 0.025, tile_size - 0.008),
				Vector3((x + 0.5) * tile_size - courtyard_size.x * 0.5, 0.0, (z + 0.5) * tile_size - courtyard_size.y * 0.5), tile)
	var back: float = -courtyard_size.y * 0.5
	# Two wings preserve the central doorway and leave the combat floor open.
	for side: float in [-1.0, 1.0]:
		var center: float = side * (courtyard_size.x * 0.25 + 0.9)
		var width: float = courtyard_size.x * 0.5 - 2.0
		_box(Vector3(width, 0.22, 1.25), Vector3(center, 0.1, back), wood)
		_box(Vector3(width, 2.9, 0.12), Vector3(center, 1.65, back - 0.2), paper)
		_box(Vector3(width + 0.3, 0.2, 1.6), Vector3(center, 3.2, back - 0.2), roof)
		for y: float in [0.35, 1.7, 3.0]:
			_box(Vector3(width, 0.09, 0.16), Vector3(center, y, back - 0.1), wood)
		for post: int in range(7):
			_box(Vector3(0.09, 2.85, 0.18), Vector3(center - width * 0.5 + width * post / 6.0, 1.65, back - 0.08), wood)
		for shrub: int in range(7):
			var bush := MeshInstance3D.new()
			var shape := SphereMesh.new()
			shape.radius = 0.55
			shape.height = 0.65
			shape.radial_segments = 7
			shape.rings = 3
			bush.mesh = shape
			bush.material_override = moss
			bush.position = Vector3(side * (courtyard_size.x * 0.5 - 0.6), 0.22, -courtyard_size.y * 0.4 + shrub * courtyard_size.y * 0.13)
			add_child(bush)
	_apply_profile()


func _exit_tree() -> void:
	if _profile != null and _profile.changed.is_connected(_apply_profile):
		_profile.changed.disconnect(_apply_profile)


func _material(color: Color) -> StylizedMaterial:
	var material := StylizedMaterial.new()
	material.base_color = color
	material.roughness = 0.95
	_materials.append(material)
	return material


func _box(dimensions: Vector3, center: Vector3, material: Material) -> void:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	instance.mesh = box
	instance.material_override = material
	instance.position = center
	add_child(instance)


func _apply_profile() -> void:
	visible = _profile.light_band_softness > 0.0
	for i: int in range(_legacy_visuals.size()):
		_legacy_visuals[i].visible = not visible and _legacy_visibility[i]
	for material: StylizedMaterial in _materials:
		material.apply_profile(_profile)
