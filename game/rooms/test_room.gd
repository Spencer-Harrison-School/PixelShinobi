class_name TestRoom
extends Node3D
## Encounter directors drive this signal (true while enemies remain).

signal encounter_lock_changed(locked: bool)


func _ready() -> void:
	encounter_lock_changed.connect($Door.set_locked)


func set_encounter_locked(locked: bool) -> void:
	encounter_lock_changed.emit(locked)
