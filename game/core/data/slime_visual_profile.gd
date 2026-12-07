class_name SlimeVisualProfile
extends Resource

@export var body_color: Color = Color("57d96e")
@export var core_color: Color = Color("249947")
@export_range(0.1, 1.0) var opacity: float = 0.56
@export_range(0.1, 1.0) var edge_opacity: float = 0.9
@export var radius: float = 0.65
@export var height: float = 1.0
@export_range(16, 96, 1) var segments: int = 48
@export_range(8, 64, 1) var rings: int = 24
@export var flatten_power: float = 1.5
@export var cycle_frequency: float = 2.2
@export var compression: float = 0.18
@export var forward_stretch: float = 0.16
@export var settling_speed: float = 9.0
@export var idle_breath: float = 0.025
@export var tilt: float = 0.08
@export var eye_spacing: float = 0.19
@export var eye_height: float = 0.57
@export var eye_size: Vector3 = Vector3(0.07, 0.105, 0.035)
@export var shadow_radius: float = 0.62
