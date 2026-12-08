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

@export_group("Turn follow-through")
## T-132: seconds for the body to catch up with a new heading (time constant; about three of
## these to finish). 0 turns the body with the stick, as before.
@export_range(0.0, 0.25, 0.005) var turn_follow_time: float = 0.05
## The body never trails the heading by more than this (degrees), so a reversal doesn't whirl.
@export_range(0.0, 180.0, 1.0) var turn_follow_max_degrees: float = 110.0
## Share of the trailing turn the chest has already made (0 to 1): shoulders lead the hips.
@export_range(0.0, 1.0, 0.01) var chest_lead: float = 0.4
## Share of the trailing turn the head has already made (0 to 1): the eyes go first.
@export_range(0.0, 1.0, 0.01) var head_lead: float = 0.8
## Most either the chest or the neck twists to lead (degrees).
@export_range(0.0, 90.0, 1.0) var lead_twist_max_degrees: float = 40.0

@export_group("Speed posture")
## T-132: how far the torso stands up from the run clip's lean as the run slows toward a stop
## (degrees at zero speed; none at the reference speed). Only while the run clip plays.
@export_range(0.0, 45.0, 0.5) var slow_upright_degrees: float = 24.0
## Extra forward lean for each reference speed above the reference speed (degrees).
@export_range(0.0, 45.0, 0.5) var fast_lean_degrees: float = 10.0
## The extra forward lean stops here (degrees).
@export_range(0.0, 45.0, 0.5) var fast_lean_max_degrees: float = 12.0
## Seconds for the speed posture to follow the speed.
@export_range(0.0, 0.5, 0.01) var speed_posture_time: float = 0.12
## The clip the speed posture belongs to.
@export var run_clip: StringName = &"run"

@export_group("Stride")
## T-133: share of a change of speed taken by the stride (as a power); the step rate takes the
## rest. 0 is the old behaviour: the clip only plays faster or slower.
@export_range(0.0, 1.0, 0.01) var stride_share: float = 0.45
## Shortest and longest stride, as multiples of the clip's. Past these the rate takes over.
@export var stride_range: Vector2 = Vector2(0.45, 1.15)
## Metres the hips sink for each whole stride of extra length, so the leg can reach.
@export var stride_hips_drop: float = 0.3
## The leg never straightens past this share of its length.
@export_range(0.8, 1.0, 0.001) var leg_max_reach: float = 0.985
## T-134: fastest the stride changes inside the run (strides per second), so a one-tick dip of
## speed on a cut doesn't jump the legs. 0 follows the speed exactly.
@export_range(0.0, 30.0, 0.5) var stride_slew: float = 6.0
## Thigh, shin, foot and toe (the ball of the foot, the point that plants) for each leg.
@export var leg_bones: Array[StringName] = [
	&"Thigh_L", &"Shin_L", &"Foot_L", &"Toe_L", &"Thigh_R", &"Shin_R", &"Foot_R", &"Toe_R"]
