class_name TestRoom
extends PixelRenderController
## Encounter directors drive this signal (true while enemies remain).

signal encounter_lock_changed(locked: bool)


@onready var room_world: Node3D = $WorldViewport/RoomWorld


func _ready() -> void:
	style_profile = style_profile.duplicate() as VisualStyleProfile
	style_profile.ortho_size = 23.0
	super._ready()
	var camera: PixelCameraController = room_world.get_node("PixelCameraController") as PixelCameraController
	camera.style_profile = style_profile
	var lighting: EnvironmentLightingController = room_world.get_node("EnvironmentLighting") as EnvironmentLightingController
	lighting.style_profile = style_profile
	var edges: EdgePass = room_world.get_node("EdgePass") as EdgePass
	edges.style_profile = style_profile
	var player: PlayerController = room_world.get_node("Player") as PlayerController
	player.apply_style_profile(style_profile)
	encounter_lock_changed.connect(room_world.get_node("Door").set_locked)


func set_encounter_locked(locked: bool) -> void:
	encounter_lock_changed.emit(locked)
