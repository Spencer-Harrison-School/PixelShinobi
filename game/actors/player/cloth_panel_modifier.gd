class_name ClothPanelModifier
extends SkeletonModifier3D
## Hinged, clamped follow-through for stiff cloth panels (T-031). Each panel's hem is a damped
## point that chases its animated position in world space. The panel then turns about the
## bone's own X axis (the body's side axis) toward that point, clamped by
## ClothPanelSpring's outward and inward limits. When the hem is at rest it snaps exactly to
## the animated pose, so a still character renders identical frames.

## Longest simulation substep; a frame is split into equal substeps no longer than this.
const STEP: float = 1.0 / 120.0
## Longest frame simulated; a longer hitch (a load, a breakpoint) is clipped, not caught up.
const MAX_FRAME: float = 0.1
## The hem is asleep when it is this close to its target (m) and this slow (m/s).
const SLEEP_DISTANCE: float = 0.0005
const SLEEP_SPEED: float = 0.005
## How far past a limit (as a multiple of it) the simulated hem may go before it is stopped.
const SIM_OVERRUN: float = 1.5

var panels: Array[ClothPanelSpring] = []

var _bones: PackedInt32Array = []
var _pos: Array[Vector3] = []
var _vel: Array[Vector3] = []
var _target_prev: Array[Vector3] = []
var _head_prev: Array[Vector3] = []
## Asleep: the hem is at rest on its target and the target hasn't moved, so the bone is left
## exactly as animated.
var _asleep: Array[bool] = []
var _initialised: bool = false


func setup(panel_list: Array[ClothPanelSpring]) -> void:
	panels = panel_list
	_initialised = false


func reset() -> void:
	_initialised = false


## The panel's current swing past its animated angle, in degrees (+ is outward). For tests.
var last_angles: PackedFloat32Array = []


func _process_modification_with_delta(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or panels.is_empty():
		return
	if not _initialised:
		_init_state(sk)
	var to_world: Transform3D = sk.global_transform
	var count: int = _bones.size()
	var targets: Array[Vector3] = []
	targets.resize(count)
	var heads: Array[Vector3] = []
	heads.resize(count)
	for i: int in count:
		if _bones[i] < 0:
			continue
		var pose: Transform3D = sk.get_bone_global_pose(_bones[i])
		targets[i] = to_world * (pose.origin + pose.basis.y.normalized() * panels[i].length)
		heads[i] = to_world * pose.origin

	# Equal substeps no longer than STEP; the target moves linearly across the frame. ClothSprings
	# runs this in the physics step, so the target moves exactly once per substep batch.
	var frame: float = clampf(delta, 0.0, MAX_FRAME)
	var steps: int = ceili(frame / STEP) if frame > 0.0 else 0
	var h: float = frame / steps if steps > 0 else 0.0
	for i: int in count:
		if _bones[i] < 0:
			continue
		var p: ClothPanelSpring = panels[i]
		var from: Vector3 = _target_prev[i]
		var to: Vector3 = targets[i]
		var head_from: Vector3 = _head_prev[i]
		var head_to: Vector3 = heads[i]
		var target_vel: Vector3 = (to - from) / frame if steps > 0 else Vector3.ZERO
		var head_vel: Vector3 = (head_to - head_from) / frame if steps > 0 else Vector3.ZERO
		if _asleep[i] and to.distance_squared_to(from) < 1e-12 and head_to.distance_squared_to(head_from) < 1e-12:
			continue
		_asleep[i] = false
		for s: int in steps:
			var f: float = float(s + 1) / float(steps)
			var target: Vector3 = from.lerp(to, f)
			var head: Vector3 = head_from.lerp(head_to, f)
			var v: Vector3 = _vel[i]
			v += (target - _pos[i]) * p.stiffness * h
			v -= (v - target_vel) * (1.0 - exp(-p.damping * h))
			v *= exp(-p.air_drag * h)
			var pos: Vector3 = _pos[i] + v * h
			# A pendulum: the hem stays one panel length from the bone head, and loses the part of
			# its speed that would stretch or squash the panel.
			var arm: Vector3 = pos - head
			if arm.length_squared() > 1e-10:
				var n: Vector3 = arm.normalized()
				pos = head + n * p.length
				v -= n * (v - head_vel).dot(n)
			_vel[i] = v
			_pos[i] = pos
		if steps > 0:
			_target_prev[i] = to
			_head_prev[i] = head_to
		if (_pos[i] - to).length() < SLEEP_DISTANCE and (_vel[i] - target_vel).length() < SLEEP_SPEED:
			_pos[i] = to
			_vel[i] = target_vel
			_asleep[i] = target_vel.length_squared() < SLEEP_SPEED * SLEEP_SPEED

	last_angles.resize(count)
	var to_skel: Transform3D = to_world.affine_inverse()
	for i: int in count:
		last_angles[i] = 0.0
		if _bones[i] < 0 or _asleep[i]:
			continue
		var p: ClothPanelSpring = panels[i]
		var pose: Transform3D = sk.get_bone_global_pose(_bones[i])
		var axis: Vector3 = pose.basis.x.normalized()
		var anim_dir: Vector3 = pose.basis.y.normalized()
		var sim_dir: Vector3 = (to_skel * _pos[i]) - pose.origin
		sim_dir -= axis * sim_dir.dot(axis)
		if sim_dir.length_squared() < 1e-8:
			continue
		sim_dir = sim_dir.normalized()
		var angle: float = atan2(axis.dot(anim_dir.cross(sim_dir)), anim_dir.dot(sim_dir))
		# +1 when turning about +axis moves the hem away from the body.
		var out_sign: float = signf(axis.dot(anim_dir.cross(p.outward)))
		if out_sign == 0.0:
			out_sign = 1.0
		var lim_in: float = deg_to_rad(p.max_inward_degrees)
		var lim_out: float = deg_to_rad(p.max_outward_degrees)
		# The simulated hem may run past a limit by half again before it is stopped; what is shown
		# eases into the limit along tanh, so there is no visible hard stop.
		var raw: float = angle * out_sign
		var held: float = clampf(raw, -lim_in * SIM_OVERRUN, lim_out * SIM_OVERRUN)
		if not is_equal_approx(held, raw):
			# Past the overrun: put the hem there and drop its speed into the limit.
			var limited_dir: Vector3 = anim_dir.rotated(axis, held * out_sign)
			var hem: Vector3 = to_world * (pose.origin + limited_dir * p.length)
			var into: Vector3 = (_pos[i] - hem)
			if into.length_squared() > 1e-10:
				var n: Vector3 = into.normalized()
				var vn: float = _vel[i].dot(n)
				if vn > 0.0:
					_vel[i] -= n * vn
			_pos[i] = hem
		var outward_angle: float = _soft_limit(held, lim_in, lim_out)
		last_angles[i] = rad_to_deg(outward_angle)
		if is_zero_approx(outward_angle):
			continue
		pose.basis = Basis(axis, outward_angle * out_sign) * pose.basis
		sk.set_bone_global_pose(_bones[i], pose)


func _init_state(sk: Skeleton3D) -> void:
	var count: int = panels.size()
	_bones.resize(count)
	_pos.resize(count)
	_vel.resize(count)
	_target_prev.resize(count)
	_head_prev.resize(count)
	_asleep.resize(count)
	for i: int in count:
		_bones[i] = sk.find_bone(panels[i].bone) if panels[i] != null else -1
		if _bones[i] < 0:
			continue
		var pose: Transform3D = sk.get_bone_global_pose(_bones[i])
		var hem: Vector3 = sk.global_transform * (pose.origin + pose.basis.y.normalized() * panels[i].length)
		_pos[i] = hem
		_vel[i] = Vector3.ZERO
		_target_prev[i] = hem
		_head_prev[i] = sk.global_transform * pose.origin
		_asleep[i] = false
	_initialised = true


## The shown swing: follows `angle` near 0, and eases toward -lim_in or lim_out without ever
## reaching past them.
static func _soft_limit(angle: float, lim_in: float, lim_out: float) -> float:
	if angle >= 0.0:
		return lim_out * tanh(angle / lim_out) if lim_out > 0.0 else 0.0
	return -lim_in * tanh(-angle / lim_in) if lim_in > 0.0 else 0.0
