class_name RoomDoor
extends StaticBody3D

signal lock_changed(locked: bool)

@export var starts_locked: bool = false
var locked: bool = false


func _ready() -> void:
	set_locked(starts_locked)


func set_locked(value: bool) -> void:
	locked = value
	$CollisionShape3D.set_deferred("disabled", not locked)
	$MeshInstance3D.visible = locked
	lock_changed.emit(locked)
