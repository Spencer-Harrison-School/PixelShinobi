class_name EnemyAttackPose
extends Resource
## Authored presentation keys. Sampling is pure: it cannot change attack timing or damage.
enum Phase { NONE, WINDUP, ACTIVE, RECOVERY }

@export var cue: AudioStream
@export var windup_position: Vector3 = Vector3(0.0, -0.18, -0.18)
@export var windup_degrees: Vector3 = Vector3(-28.0, -25.0, 0.0)
@export var windup_left_arm: Vector3 = Vector3(-65.0, 0.0, -35.0)
@export var windup_right_arm: Vector3 = Vector3(35.0, 0.0, 45.0)
@export var contact_position: Vector3 = Vector3(0.0, -0.1, 0.2)
@export var contact_degrees: Vector3 = Vector3(24.0, 15.0, 0.0)
@export var contact_left_arm: Vector3 = Vector3(-45.0, 0.0, -40.0)
@export var contact_right_arm: Vector3 = Vector3(-100.0, 0.0, 20.0)
@export var recovery_position: Vector3 = Vector3(0.0, -0.16, 0.28)
@export var recovery_degrees: Vector3 = Vector3(32.0, 22.0, -12.0)
@export var guard_left_arm: Vector3 = Vector3(-35.0, 0.0, -20.0)
@export var guard_right_arm: Vector3 = Vector3(-35.0, 0.0, 20.0)
@export var windup_elbows: Vector2 = Vector2(55.0, 75.0)
@export var contact_elbows: Vector2 = Vector2(65.0, 12.0)
@export var guard_elbows: Vector2 = Vector2(65.0, 65.0)
## Start already loaded; the rest of the wind-up deepens the same readable pose.
@export_range(0.0, 1.0) var initial_load: float = 0.85
## Hold the overextension briefly, then slowly re-guard for the rest of recovery.
@export_range(0.0, 0.9) var recovery_hold: float = 0.2


func sample(phase: Phase, progress: float, strength: float = 1.0) -> Dictionary:
	var t: float = clampf(progress, 0.0, 1.0)
	var position: Vector3 = Vector3.ZERO
	var degrees: Vector3 = Vector3.ZERO
	var left: Vector3 = guard_left_arm
	var right: Vector3 = guard_right_arm
	var elbows: Vector2 = guard_elbows
	match phase:
		Phase.WINDUP:
			var load_weight: float = lerpf(initial_load, 1.0, smoothstep(0.0, 1.0, t))
			position = windup_position * load_weight
			degrees = windup_degrees * load_weight
			left = windup_left_arm
			right = windup_right_arm
			elbows = windup_elbows
		Phase.ACTIVE:
			# Damage can land on the first active frame. Snap to contact at that boundary;
			# the source clip supplies the active limb motion, followed by recovery below.
			position = contact_position
			degrees = contact_degrees
			left = contact_left_arm
			right = contact_right_arm
			elbows = contact_elbows
		Phase.RECOVERY:
			var settle: float = smoothstep(recovery_hold, 1.0, t)
			var follow: float = smoothstep(0.0, maxf(recovery_hold, 0.001), t)
			position = contact_position.lerp(recovery_position, follow) * (1.0 - settle)
			degrees = contact_degrees.lerp(recovery_degrees, follow) * (1.0 - settle)
			left = contact_left_arm.lerp(guard_left_arm, settle)
			right = contact_right_arm.lerp(guard_right_arm, settle)
			elbows = contact_elbows.lerp(guard_elbows, settle)
	return {"position": position * strength, "rotation": degrees * (PI / 180.0) * strength,
		"left_arm": left * (PI / 180.0), "right_arm": right * (PI / 180.0),
		"elbows": elbows * (PI / 180.0)}
