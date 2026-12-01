class_name CharacterMovementProfile
extends Resource
## Shared low-surface traversal and prototype enemy locomotion tuning.
@export var max_step_height: float = 0.3
@export var floor_snap_distance: float = 0.35
@export var minimum_step_height: float = 0.015
## Look past the capsule's rounded toe even when accelerating from a blocked standstill.
@export var step_forward_probe: float = 0.12
@export var test_margin: float = 0.001
@export var acceleration: float = 150.0
@export var reference_run_speed: float = 6.0
@export var release_threshold: float = 0.4
@export var skid_cancel_threshold: float = 0.55
@export var skid_min_speed_fraction: float = 0.75
@export var skid_min_time: float = 0.18
@export var release_grace: float = 0.12
@export var slide_distance: float = 0.6
@export var slide_duration: float = 0.2
@export var launch_max_speed: float = 1.5
