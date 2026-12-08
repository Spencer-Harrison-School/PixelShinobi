class_name RunPostureSpring
extends RefCounted
## T-131: the lean itself, with no nodes. A horizontal vector in world space: its direction is
## the way the head tips, its length the angle in radians. Changes of velocity kick it; a damped
## spring brings it back upright.

var lean: Vector2 = Vector2.ZERO          # world x, z
var lean_velocity: Vector2 = Vector2.ZERO # radians per second


func reset() -> void:
	lean = Vector2.ZERO
	lean_velocity = Vector2.ZERO


## `dv` is the change of planar velocity this tick (world x, z; m/s). `forward` is the unit
## facing (world x, z) after the change: it decides how much of the kick counts as a launch, a
## brake or a bank.
func kick(dv: Vector2, forward: Vector2, profile: RunPostureProfile) -> void:
	if profile == null or dv.length() < profile.min_kick or forward.is_zero_approx():
		return
	forward = forward.normalized()
	var right: Vector2 = Vector2(-forward.y, forward.x)
	var along: float = dv.dot(forward)
	var across: float = dv.dot(right)
	var along_degrees: float = profile.launch_degrees if along >= 0.0 else profile.brake_degrees
	var per_mps: float = _kick_gain(profile) / maxf(profile.reference_speed, 0.01)
	lean_velocity += forward * along * deg_to_rad(along_degrees) * per_mps
	lean_velocity += right * across * deg_to_rad(profile.bank_degrees) * per_mps


func step(delta: float, profile: RunPostureProfile) -> void:
	if profile == null or delta <= 0.0:
		return
	# Exact solution of the damped spring over `delta`: the same swing at any frame rate, and a
	# long hitch can't blow it up.
	var omega: float = TAU * profile.settle_hz
	var zeta: float = clampf(profile.damping_ratio, 0.05, 0.999)
	var decay: float = zeta * omega
	var ringing: float = omega * sqrt(1.0 - zeta * zeta)
	var envelope: float = exp(-decay * delta)
	var c: float = cos(ringing * delta)
	var s: float = sin(ringing * delta)
	var from: Vector2 = lean
	var speed: Vector2 = lean_velocity
	lean = envelope * (from * c + (speed + decay * from) / ringing * s)
	lean_velocity = envelope * (speed * c - (decay * speed + omega * omega * from) / ringing * s)
	var limit: float = deg_to_rad(profile.max_degrees)
	if lean.length() > limit:
		lean = lean.normalized() * limit
		# Keep only the part of the velocity that isn't pushing further out.
		var outward: float = lean_velocity.dot(lean.normalized())
		if outward > 0.0:
			lean_velocity -= lean.normalized() * outward
	if lean.length_squared() < 1e-10 and lean_velocity.length_squared() < 1e-8:
		reset()


func is_upright() -> bool:
	return lean == Vector2.ZERO and lean_velocity == Vector2.ZERO


## Lean speed (as a multiple of the peak angle, per second) that makes one kick peak at exactly
## that angle: the impulse response of the damped spring peaks at (v0 / omega) * exp(-zeta * phi
## / sqrt(1 - zeta^2)), with phi = acos(zeta).
static func _kick_gain(profile: RunPostureProfile) -> float:
	var omega: float = TAU * profile.settle_hz
	var zeta: float = clampf(profile.damping_ratio, 0.05, 0.999)
	var root: float = sqrt(1.0 - zeta * zeta)
	return omega * exp(zeta * acos(zeta) / root)
