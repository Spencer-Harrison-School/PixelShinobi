class_name PlayerJumpProfile
extends Resource

@export var takeoff_duration: float = 0.08
@export var air_duration: float = 0.68
@export var landing_duration: float = 0.14
@export var apex_height: float = 1.05
@export_range(0.0, 1.0) var air_move_scale: float = 0.85
@export var pose_blend: float = 0.05
@export var ceiling_margin: float = 0.015
