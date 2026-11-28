class_name CombatFeedbackProfile
extends Resource
@export var enabled: bool = true
@export var presentation_hold_enabled: bool = true
@export var light_hold: float = 0.02
@export var heavy_hold: float = 0.05
@export var burst_duration: float = 0.16
@export var light_size: float = 0.18
@export var heavy_size: float = 0.32
@export var max_bursts: int = 12
@export var recoil_duration: float = 0.18
@export var recoil_distance: float = 0.10
@export var deflections_enabled: bool = true
@export var deflection_duration: float = 0.10
@export var sound_enabled: bool = true
@export_range(0.0, 1.0) var sound_volume: float = 0.2
@export var rumble_enabled: bool = false
@export_range(0.0, 1.0) var rumble_strength: float = 0.15

@export var camera_impulse_enabled: bool = false
@export var camera_impulse_distance: float = 0.025
@export var camera_impulse_duration: float = 0.09
