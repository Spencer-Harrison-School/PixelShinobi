class_name RoomCameraRig
extends Node3D
## Logical follow position; a snapped render camera can be attached independently.

@export var target: Node3D
@export var follow_speed: float = 9.0
@export_range(30.0, 45.0) var pitch_degrees: float = 35.0
@export var camera_distance: float = 24.0
@export var orthographic_size: float = 23.0

@onready var camera: Camera3D = $Camera3D


func _ready() -> void:
	if target != null:
		global_position = target.global_position
	var pitch: float = deg_to_rad(pitch_degrees)
	camera.position = Vector3(0.0, sin(pitch), cos(pitch)) * camera_distance
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = orthographic_size


func _physics_process(delta: float) -> void:
	if target != null:
		global_position = global_position.lerp(target.global_position, 1.0 - exp(-follow_speed * delta))
