class_name RunPostureProfile
extends Resource
## T-131: tuning for the run posture layer (RunPosture). Every change of velocity kicks a damped
## spring; the body leans along the kick, overshoots a little and settles. Visual only.

@export var enabled: bool = true

@export_group("Peak lean")
## A velocity change of this size (m/s) produces the peak angles below. The run speed.
@export var reference_speed: float = 9.0
## Peak lean into a sideways change of velocity (a 90 degree cut at full run), degrees.
@export_range(0.0, 45.0, 0.5) var bank_degrees: float = 16.0
## Peak forward plunge when speeding up by the reference speed (a start), degrees. Small: the
## run clip already leans 42 degrees and `run_launch` has its own pose.
@export_range(0.0, 45.0, 0.5) var launch_degrees: float = 7.0
## Peak rear-up when slowing by the reference speed (a stop), degrees.
@export_range(0.0, 45.0, 0.5) var brake_degrees: float = 12.0
## The lean never exceeds this, however hard the kicks stack (a reversal is two speeds), degrees.
@export_range(0.0, 60.0, 0.5) var max_degrees: float = 24.0

@export_group("Spring")
## How fast the lean swings in and settles (Hz). Higher is snappier.
@export_range(0.5, 8.0, 0.05) var settle_hz: float = 2.6
## 1 settles with no overshoot; lower swings past upright and back.
@export_range(0.2, 1.0, 0.01) var damping_ratio: float = 0.62
## Velocity changes smaller than this (m/s in one tick) are ignored: stick noise.
@export var min_kick: float = 0.05

@export_group("Where the lean goes")
## Share of the lean taken by the whole body tipping about a point on the floor under the hips.
## The rest goes up the spine. High tips like a board and lifts the planted foot.
@export_range(0.0, 1.0, 0.01) var hips_share: float = 0.35
## Share of the lean bent into the spine bone; what is left after hips and spine goes to the chest.
@export_range(0.0, 1.0, 0.01) var spine_share: float = 0.33
## How much of the total lean the head turns back, to keep the eyes level (0 to 1).
@export_range(0.0, 1.0, 0.01) var head_level: float = 0.6
@export var hips_bone: StringName = &"Hips"
@export var spine_bone: StringName = &"Spine"
@export var chest_bone: StringName = &"Chest"
@export var head_bone: StringName = &"Head"
