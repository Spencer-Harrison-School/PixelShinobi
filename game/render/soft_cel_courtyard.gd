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
var _walls: Array[StaticBody3D] = []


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
		_box(Vector3(width, 2.9, 0.12), Vector3(center, 1.65, back - 0.2), paper, true)
		var roof_plane: MeshInstance3D = _box(Vector3(width + 0.7, 0.18, 2.8), Vector3(center, 3.45, back - 0.4), roof)
		roof_plane.rotation.x = -0.16
		_box(Vector3(width + 0.8, 0.12, 0.12), Vector3(center, 3.22, back + 1.0), wood)
		for crossbeam: float in [-1.0, 1.0]:
			_box(Vector3(0.22, 3.2, 0.24), Vector3(center + crossbeam * width * 0.48, 1.6, back + 0.15), wood)
		for panel: int in range(5):
			_box(Vector3(width, 0.035, 0.13), Vector3(center, 0.55 + panel * 0.46, back - 0.05), wood)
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
	# A restrained vermilion gateway frames the existing central door.
	var lacquer: StylizedMaterial = _material(Color("993e37"))
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.28, 3.65, 0.3), Vector3(side * 1.85, 1.8, back), wood)
	_box(Vector3(4.3, 0.26, 0.65), Vector3(0.0, 3.65, back), lacquer)
	_box(Vector3(4.8, 0.14, 0.85), Vector3(0.0, 3.85, back), roof)
	var bark: StylizedMaterial = _material(Color("49392f"))
	var leaves: StylizedMaterial = _material(Color("a2503f"))
	for side: float in [-1.0, 1.0]:
		var origin := Vector3(side * (courtyard_size.x * 0.5 - 1.2), 0.0, back + 1.8)
		_box(Vector3(0.25, 3.6, 0.3), origin + Vector3.UP * 1.8, bark)
		for cluster: int in range(5):
			var canopy := MeshInstance3D.new()
			var shape := SphereMesh.new()
			shape.radius = 1.15
			shape.height = 1.3
			shape.radial_segments = 7
			shape.rings = 3
			canopy.mesh = shape
			canopy.material_override = leaves
			var angle: float = cluster * TAU / 5.0
			canopy.position = origin + Vector3(cos(angle) * 0.8, 3.5 + (cluster % 2) * 0.5, sin(angle) * 0.65)
			add_child(canopy)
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


func _box(dimensions: Vector3, center: Vector3, material: Material, collidable: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = dimensions
	instance.mesh = box
	instance.material_override = material
	instance.position = center
	add_child(instance)
	if collidable:
		var body := StaticBody3D.new()
		var collision := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = dimensions
		collision.shape = shape
		body.position = center
		body.add_child(collision)
		add_child(body)
		_walls.append(body)
	return instance


func _apply_profile() -> void:
	visible = _profile.light_band_softness > 0.0
	for i: int in range(_legacy_visuals.size()):
		_legacy_visuals[i].visible = not visible and _legacy_visibility[i]
	for wall: StaticBody3D in _walls:
		wall.collision_layer = 1 if visible else 0
	for material: StylizedMaterial in _materials:
		material.apply_profile(_profile)
