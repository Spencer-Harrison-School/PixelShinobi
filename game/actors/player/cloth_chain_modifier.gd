class_name ClothChainModifier
extends SkeletonModifier3D
## T-069: soft, floaty cloth on bone chains: the coat panels and scarf pennons.
##
## Each chain is a row of points: the head of every bone from root to end, plus a tip at the hem.
## The first point rides the animated parent. The others move in world space (Verlet):
## - a spring pulls them toward the animated pose (`stiffness`, low = floaty);
## - `damping` calms motion relative to that pose;
## - `air_drag` calms motion relative to the world, so cloth trails and streams back when the
##   body runs and swings out on a turn;
## - constraints keep segment lengths, limit how far each segment turns from its animated
##   direction, push points out of the body capsules, and keep linked neighbours in a skirt
##   from pulling apart.
## When nothing moves, a chain falls asleep and is drawn from the same points every frame, so
## a still character renders identical pixels. Runs on the physics clock (see ClothSprings).

## Longest substep; a frame is split into equal substeps no longer than this.
const STEP: float = 1.0 / 60.0
## Longest frame simulated; a longer hitch is clipped, not caught up.
const MAX_FRAME: float = 0.1
## Constraint passes per substep.
const ITERATIONS: int = 1
## A chain sleeps when every point moved less than this in the last frame (m) and its animated
## pose hasn't moved.
const SLEEP_MOTION: float = 0.0002
## Animated points that moved less than this (m) count as not moving.
const STILL: float = 0.00001
## Extra reach when choosing which body capsules a chain can touch (m).
const NEAR_MARGIN: float = 0.05

var chains: Array[ClothSpringChain] = []
var colliders: Array[ClothSpringCollider] = []
var link_max_stretch: float = 1.25
var link_max_gap_degrees: float = 70.0

## Per chain: degrees between the animated and simulated hem direction (last segment). For the
## lab and tests.
var last_deflections: PackedFloat32Array = []


class SimChain:
	var cfg: ClothSpringChain
	var bones: PackedInt32Array = []
	var pos: PackedVector3Array = []      # world, one per bone head plus the tip
	var prev: PackedVector3Array = []
	var target: PackedVector3Array = []   # animated, this frame
	var target_prev: PackedVector3Array = []
	var anim: Array[Transform3D] = []     # animated global poses (skeleton space)
	var asleep: bool = false
	var parent: int = -1                  # animated bone the chain hangs from
	var near: PackedInt32Array = []       # capsules this chain can reach this frame
	var length: float = 0.0               # root to hem, along the animated pose


class Link:
	var a: int
	var b: int


var _sim: Array[SimChain] = []
var _links: Array[Link] = []
var _col_bones: PackedInt32Array = []
var _cap_a: PackedVector3Array = []
var _cap_b: PackedVector3Array = []
var _cap_mid: PackedVector3Array = []
var _cap_r: PackedFloat32Array = []
var _cap_reach: PackedFloat32Array = []
var _initialised: bool = false


func setup(profile: ClothSpringProfile) -> void:
	chains = profile.chains
	colliders = profile.colliders
	link_max_stretch = profile.link_max_stretch
	link_max_gap_degrees = profile.link_max_gap_degrees
	_initialised = false


## Restart every chain from the current animated pose (teleport, respawn, cut).
func reset() -> void:
	_initialised = false


## World positions of a chain's points (bone heads, then the tip), or empty. For tests and tools.
func chain_points(chain_id: StringName) -> PackedVector3Array:
	for c: SimChain in _sim:
		if c.cfg.id == chain_id:
			return c.pos
	return PackedVector3Array()


## World positions the clip alone would give the same points.
func chain_targets(chain_id: StringName) -> PackedVector3Array:
	for c: SimChain in _sim:
		if c.cfg.id == chain_id:
			return c.target
	return PackedVector3Array()


func is_chain_asleep(chain_id: StringName) -> bool:
	for c: SimChain in _sim:
		if c.cfg.id == chain_id:
			return c.asleep
	return false


func _process_modification_with_delta(delta: float) -> void:
	var sk: Skeleton3D = get_skeleton()
	if sk == null or chains.is_empty():
		return
	var to_world: Transform3D = sk.global_transform
	if not _initialised:
		_init_state(sk, to_world)
	for c: SimChain in _sim:
		_read_targets(sk, c, to_world)
	_update_capsules(sk, to_world)

	var frame: float = clampf(delta, 0.0, MAX_FRAME)
	var steps: int = ceili(frame / STEP) if frame > 0.0 else 0
	var h: float = frame / steps if steps > 0 else 0.0
	var moved: Array[bool] = []
	var start: Array[PackedVector3Array] = []
	for c: SimChain in _sim:
		var m: bool = false
		for k: int in c.target.size():
			if c.target[k].distance_squared_to(c.target_prev[k]) > STILL * STILL:
				m = true
				break
		moved.append(m)
		start.append(c.pos.duplicate())
		if m:
			c.asleep = false

	for s: int in steps:
		var f: float = float(s + 1) / float(steps)
		for i: int in _sim.size():
			var c: SimChain = _sim[i]
			if c.asleep:
				continue
			_integrate(c, f, frame, h)
		for _it: int in ITERATIONS:
			for i: int in _sim.size():
				var c: SimChain = _sim[i]
				if c.asleep:
					continue
				_constrain_chain(c, f)
			_constrain_links(f)
		# Collisions last, so neither the length nor the link constraints leave a point in the body.
		for i: int in _sim.size():
			var c: SimChain = _sim[i]
			if not c.asleep and c.cfg.collide:
				_collide(c)

	last_deflections.resize(_sim.size())
	var to_skel: Transform3D = to_world.affine_inverse()
	for i: int in _sim.size():
		var c: SimChain = _sim[i]
		if steps > 0:
			c.target_prev = c.target.duplicate()
		if not c.asleep and not moved[i] and steps > 0:
			var still: bool = true
			for k: int in c.pos.size():
				if c.pos[k].distance_squared_to(start[i][k]) > SLEEP_MOTION * SLEEP_MOTION:
					still = false
					break
			if still:
				# Freeze: no velocity left, and the same points are drawn every frame from now on.
				c.prev = c.pos.duplicate()
				c.asleep = true
		_write(sk, c, to_skel)
		var n: int = c.pos.size() - 1
		var a: Vector3 = c.target[n] - c.target[n - 1]
		var b: Vector3 = c.pos[n] - c.pos[n - 1]
		last_deflections[i] = rad_to_deg(a.angle_to(b)) if a.length_squared() > 1e-10 and b.length_squared() > 1e-10 else 0.0


func _init_state(sk: Skeleton3D, to_world: Transform3D) -> void:
	_sim.clear()
	_links.clear()
	for cfg: ClothSpringChain in chains:
		if cfg == null:
			continue
		var root: int = sk.find_bone(cfg.root_bone)
		var end: int = sk.find_bone(cfg.end_bone)
		if root < 0 or end < 0:
			push_warning("ClothChainModifier: chain %s names a missing bone" % cfg.id)
			continue
		var bones: PackedInt32Array = []
		var b: int = end
		while b >= 0:
			bones.insert(0, b)
			if b == root:
				break
			b = sk.get_bone_parent(b)
		if bones.is_empty() or bones[0] != root:
			push_warning("ClothChainModifier: %s is not above %s" % [cfg.root_bone, cfg.end_bone])
			continue
		var c := SimChain.new()
		c.cfg = cfg
		c.bones = bones
		c.parent = sk.get_bone_parent(root)
		_read_targets(sk, c, to_world)
		c.pos = c.target.duplicate()
		c.prev = c.target.duplicate()
		c.target_prev = c.target.duplicate()
		_sim.append(c)
	_build_links(sk)
	_col_bones.resize(colliders.size())
	for i: int in colliders.size():
		_col_bones[i] = sk.find_bone(colliders[i].bone) if colliders[i] != null else -1
	_cap_a.resize(colliders.size())
	_cap_b.resize(colliders.size())
	_cap_mid.resize(colliders.size())
	_cap_r.resize(colliders.size())
	_cap_reach.resize(colliders.size())
	_update_capsules(sk, to_world)
	for c: SimChain in _sim:
		_find_near(c)
	_initialised = true


## Neighbours in the same link group, ordered round the body by where their roots sit, are
## linked unless the gap between them is wider than link_max_gap_degrees (an open coat front).
func _build_links(sk: Skeleton3D) -> void:
	var groups: Dictionary = {}
	for i: int in _sim.size():
		var g: StringName = _sim[i].cfg.link_group
		if g == &"":
			continue
		var at: Vector3 = sk.get_bone_global_rest(_sim[i].bones[0]).origin
		var angle: float = atan2(at.x, at.z)
		if not groups.has(g):
			groups[g] = []
		(groups[g] as Array).append([angle, i])
	for g: StringName in groups:
		var ring: Array = groups[g]
		ring.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
		for j: int in ring.size():
			var here: Array = ring[j]
			var next: Array = ring[(j + 1) % ring.size()]
			if ring.size() < 2 or (ring.size() == 2 and j == 1):
				continue
			var gap: float = wrapf(float(next[0]) - float(here[0]), 0.0, TAU)
			if rad_to_deg(gap) > link_max_gap_degrees:
				continue
			var link := Link.new()
			link.a = here[1]
			link.b = next[1]
			_links.append(link)


func _read_targets(sk: Skeleton3D, c: SimChain, to_world: Transform3D) -> void:
	var n: int = c.bones.size()
	c.anim.resize(n)
	c.target.resize(n + 1)
	for k: int in n:
		var pose: Transform3D = sk.get_bone_global_pose(c.bones[k])
		c.anim[k] = pose
		c.target[k] = to_world * pose.origin
	var last: Transform3D = c.anim[n - 1]
	var tip: float = c.cfg.tip_length
	if tip <= 0.0:
		# No length given: the hem is one more segment as long as the last one.
		tip = last.origin.distance_to(c.anim[n - 2].origin) if n >= 2 else 0.2
	c.target[n] = to_world * (last.origin + last.basis.y.normalized() * tip)


func _integrate(c: SimChain, f: float, frame: float, h: float) -> void:
	var cfg: ClothSpringChain = c.cfg
	c.pos[0] = c.target_prev[0].lerp(c.target[0], f)
	c.prev[0] = c.pos[0]
	var g: Vector3 = Vector3.DOWN * cfg.gravity
	for k: int in range(1, c.pos.size()):
		var tgt: Vector3 = c.target_prev[k].lerp(c.target[k], f)
		var tvel: Vector3 = (c.target[k] - c.target_prev[k]) / frame
		var v: Vector3 = (c.pos[k] - c.prev[k]) / h
		var acc: Vector3 = g + (tgt - c.pos[k]) * cfg.stiffness - (v - tvel) * cfg.damping - v * cfg.air_drag
		c.prev[k] = c.pos[k]
		c.pos[k] = c.pos[k] + v * h + acc * h * h


func _constrain_chain(c: SimChain, f: float) -> void:
	var cfg: ClothSpringChain = c.cfg
	var max_angle: float = deg_to_rad(cfg.max_angle_degrees)
	for k: int in range(1, c.pos.size()):
		var t0: Vector3 = c.target_prev[k - 1].lerp(c.target[k - 1], f)
		var t1: Vector3 = c.target_prev[k].lerp(c.target[k], f)
		var rest: Vector3 = t1 - t0
		var length: float = rest.length()
		var d: Vector3 = c.pos[k] - c.pos[k - 1]
		if d.length_squared() < 1e-12 or length < 1e-6:
			c.pos[k] = c.pos[k - 1] + rest
			continue
		var dir: Vector3 = d.normalized()
		var anim_dir: Vector3 = rest / length
		var angle: float = anim_dir.angle_to(dir)
		if angle > max_angle:
			dir = anim_dir.slerp(dir, max_angle / angle).normalized()
		c.pos[k] = c.pos[k - 1] + dir * length


## Push the chain's points out of the body capsules it can reach (c.near, found once at start).
func _collide(c: SimChain) -> void:
	var r: float = c.cfg.radius
	var n: int = c.pos.size()
	for ci: int in c.near:
		var a: Vector3 = _cap_a[ci]
		var b: Vector3 = _cap_b[ci]
		var mid: Vector3 = _cap_mid[ci]
		var reach: float = _cap_reach[ci] + r
		var reach_sq: float = reach * reach
		var rr: float = _cap_r[ci] + r
		for k: int in range(1, n):
			var p: Vector3 = c.pos[k]
			# Cheap reject: further from the capsule's middle than its half length plus radius.
			if p.distance_squared_to(mid) > reach_sq:
				continue
			var out: Vector3 = _push_out(p, a, b, rr)
			if out != p:
				# Absorb the push: move the previous point with it, so contact with a leg doesn't turn
				# into speed and the cloth slides off the body instead of bouncing (jitter).
				c.prev[k] += out - p
				c.pos[k] = out


func _constrain_links(f: float) -> void:
	for link: Link in _links:
		var a: SimChain = _sim[link.a]
		var b: SimChain = _sim[link.b]
		if a.asleep and b.asleep:
			continue
		var n: int = mini(a.pos.size(), b.pos.size())
		for k: int in range(1, n):
			var rest: float = a.target_prev[k].lerp(a.target[k], f).distance_to(b.target_prev[k].lerp(b.target[k], f))
			var limit: float = rest * link_max_stretch
			var d: Vector3 = b.pos[k] - a.pos[k]
			var dist: float = d.length()
			if dist <= limit or dist < 1e-6:
				continue
			var fix: Vector3 = d * ((dist - limit) / dist * 0.5)
			if not a.asleep:
				a.pos[k] += fix
			if not b.asleep:
				b.pos[k] -= fix


## Move the profile's body capsules to this frame's pose (world space, typed arrays for speed).
func _update_capsules(sk: Skeleton3D, to_world: Transform3D) -> void:
	for i: int in colliders.size():
		if _col_bones[i] < 0:
			continue
		var col: ClothSpringCollider = colliders[i]
		var pose: Transform3D = sk.get_bone_global_pose(_col_bones[i])
		var axis: Vector3 = pose.basis.y.normalized()
		var a: Vector3 = pose.origin + axis * col.start + pose.basis * col.offset
		_cap_a[i] = to_world * a
		_cap_b[i] = to_world * (a + axis * col.length)
		_cap_mid[i] = (_cap_a[i] + _cap_b[i]) * 0.5
		_cap_r[i] = col.radius
		_cap_reach[i] = col.length * 0.5 + col.radius


## This frame's capsules as [start, end, radius] (world). For tests and tools.
func _capsules(sk: Skeleton3D, to_world: Transform3D) -> Array:
	_update_capsules(sk, to_world)
	var out: Array = []
	for i: int in colliders.size():
		if _col_bones[i] >= 0:
			out.append([_cap_a[i], _cap_b[i], _cap_r[i]])
	return out


static func _push_out(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab: Vector3 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
	var closest: Vector3 = a + ab * t
	var d: Vector3 = p - closest
	var dist_sq: float = d.length_squared()
	if dist_sq >= r * r:
		return p
	if dist_sq < 1e-12:
		return closest + Vector3.UP * r
	return closest + d / sqrt(dist_sq) * r


## Turn each bone so it points from its point to the next, keeping the clip's twist. Only the
## local rotation is set (positions stay as animated: the length constraint keeps each point on
## its parent's tail), which is far cheaper than setting global poses.
func _write(sk: Skeleton3D, c: SimChain, to_skel: Transform3D) -> void:
	var parent_basis: Basis = sk.get_bone_global_pose(c.parent).basis if c.parent >= 0 else Basis.IDENTITY
	for k: int in c.bones.size():
		var basis: Basis = c.anim[k].basis
		var anim_dir: Vector3 = to_skel.basis * (c.target[k + 1] - c.target[k])
		var sim_dir: Vector3 = to_skel.basis * (c.pos[k + 1] - c.pos[k])
		if anim_dir.length_squared() > 1e-12 and sim_dir.length_squared() > 1e-12:
			anim_dir = anim_dir.normalized()
			sim_dir = sim_dir.normalized()
			if anim_dir.dot(sim_dir) < 0.999999:
				var axis: Vector3 = anim_dir.cross(sim_dir)
				if axis.length_squared() > 1e-12:
					basis = Basis(axis.normalized(), anim_dir.angle_to(sim_dir)) * basis
		sk.set_bone_pose_rotation(c.bones[k], (parent_basis.inverse() * basis).get_rotation_quaternion())
		parent_basis = basis


## The capsules a chain can reach: it can't get further from its root than its own length (plus
## a margin for the body's motion), so a pennon never tests the shins. Found once, at start.
func _find_near(c: SimChain) -> void:
	var length: float = 0.0
	for k: int in range(1, c.target.size()):
		length += c.target[k].distance_to(c.target[k - 1])
	c.length = length
	c.near.clear()
	if not c.cfg.collide:
		return
	var root: Vector3 = c.target[0]
	for i: int in colliders.size():
		if _col_bones[i] < 0:
			continue
		var limit: float = length + _cap_r[i] + c.cfg.radius + NEAR_MARGIN
		if _segment_distance(root, _cap_a[i], _cap_b[i]) <= limit:
			c.near.append(i)


static func _segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab: Vector3 = b - a
	var t: float = clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
	return p.distance_to(a + ab * t)
