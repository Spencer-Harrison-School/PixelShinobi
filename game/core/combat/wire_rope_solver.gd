class_name WireRopeSolver
extends RefCounted
## T-094: Verlet string for the shuriken and kunai wire. Pure logic: no nodes, no scene tree.
##
## A chain of points joined by one-sided length constraints: the wire never stretches past its
## length but goes slack freely, so it sags, whips and wraps like a real string. Either end can be
## pinned to an anchor that the caller moves every step (the hand and the thrown tool). When a
## pinned end stops dead (an impact), the free middle keeps its momentum and the wire snaps
## forward and settles, with no special casing.

## Number of segments (points = segments + 1).
var segments: int = 24
## Pull toward the ground, in m/s².
var gravity: Vector3 = Vector3(0.0, -9.8, 0.0)
## Fraction of velocity lost per second (0 keeps it all; air drag on a thin wire is small).
var drag: float = 1.6
## Constraint passes per substep. More passes means a stiffer, less stretchy wire.
var iterations: int = 12
## Longest simulated step; larger deltas are split so fast throws stay stable.
var max_substep: float = 1.0 / 120.0
## Points stay at or above this height. Use -INF for no floor.
var ground_height: float = -INF
## Fraction of sliding speed kept by points resting on the ground.
var ground_friction: float = 0.35
## Spheres the wire drapes and wraps around: xyz centre, w radius.
var colliders: Array[Vector4] = []

var pin_start: bool = true
var pin_end: bool = true
var start_anchor: Vector3 = Vector3.ZERO
var end_anchor: Vector3 = Vector3.ZERO

var points: PackedVector3Array = PackedVector3Array()
var _prev: PackedVector3Array = PackedVector3Array()
var _rest: float = 1.0
var _segment: float = 1.0


## Lay the wire in a straight line from `start` to `end`, at rest, with total length `length`
## (defaults to the distance between the ends).
func reset(start: Vector3, end: Vector3, length: float = -1.0) -> void:
	segments = maxi(segments, 1)
	start_anchor = start
	end_anchor = end
	points.resize(segments + 1)
	_prev.resize(segments + 1)
	for i: int in range(segments + 1):
		var p: Vector3 = start.lerp(end, float(i) / float(segments))
		points[i] = p
		_prev[i] = p
	set_length(length if length > 0.0 else start.distance_to(end))


## Total wire length. Reeling out (or in) changes this while the wire moves.
func set_length(length: float) -> void:
	_rest = maxf(length, 0.001)
	_segment = _rest / float(maxi(segments, 1))


func length() -> float:
	return _rest


## Length along the points right now (stretches a little under fast pulls, then recovers).
func current_length() -> float:
	var total: float = 0.0
	for i: int in range(points.size() - 1):
		total += points[i].distance_to(points[i + 1])
	return total


func velocity(i: int, dt: float) -> Vector3:
	return (points[i] - _prev[i]) / maxf(dt, 1e-6)


## Add a velocity to point `i` and its neighbours, fading over `spread` points. Use it to make an
## impact or a tug travel down the wire.
func add_impulse(i: int, velocity_change: Vector3, spread: int = 0, dt: float = 1.0 / 60.0) -> void:
	for j: int in range(maxi(0, i - spread), mini(points.size(), i + spread + 1)):
		var falloff: float = 1.0 - float(absi(j - i)) / float(spread + 1)
		_prev[j] -= velocity_change * falloff * dt


func step(delta: float) -> void:
	if points.is_empty() or delta <= 0.0:
		return
	var count: int = maxi(1, ceili(delta / max_substep))
	var dt: float = delta / float(count)
	var last: int = points.size() - 1
	# Pinned ends glide to their new anchors across the substeps instead of jumping on the first.
	var from_start: Vector3 = points[0]
	var from_end: Vector3 = points[last]
	var to_start: Vector3 = start_anchor
	var to_end: Vector3 = end_anchor
	for s: int in range(count):
		var f: float = float(s + 1) / float(count)
		_substep(dt, from_start.lerp(to_start, f), from_end.lerp(to_end, f))
	start_anchor = to_start
	end_anchor = to_end


func _substep(dt: float, start_at: Vector3, end_at: Vector3) -> void:
	var last: int = points.size() - 1
	var keep: float = clampf(1.0 - drag * dt, 0.0, 1.0)
	var accel: Vector3 = gravity * dt * dt
	start_anchor = start_at
	end_anchor = end_at
	for i: int in range(points.size()):
		if _is_pinned(i, last):
			_prev[i] = points[i]  # keeps the end's velocity, so a released end flies on
			continue
		var p: Vector3 = points[i]
		var v: Vector3 = (p - _prev[i]) * keep
		if p.y <= ground_height + 1e-4:
			v.x *= ground_friction
			v.z *= ground_friction
		_prev[i] = p
		points[i] = p + v + accel
	_pin_ends(last)
	for _k: int in range(iterations):
		_constrain(last)
		_collide(last)
		_pin_ends(last)


func _is_pinned(i: int, last: int) -> bool:
	return (i == 0 and pin_start) or (i == last and pin_end)


func _pin_ends(last: int) -> void:
	if pin_start:
		points[0] = start_anchor
	if pin_end:
		points[last] = end_anchor


func _constrain(last: int) -> void:
	for i: int in range(last):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var d: Vector3 = b - a
		var dist: float = d.length()
		if dist <= _segment or dist < 1e-9:
			continue  # a string only pulls: slack segments are left alone
		var wa: float = 0.0 if _is_pinned(i, last) else 1.0
		var wb: float = 0.0 if _is_pinned(i + 1, last) else 1.0
		var w: float = wa + wb
		if w <= 0.0:
			continue
		var corr: Vector3 = d * ((dist - _segment) / dist / w)
		points[i] = a + corr * wa
		points[i + 1] = b - corr * wb


func _collide(last: int) -> void:
	for i: int in range(points.size()):
		if _is_pinned(i, last):
			continue
		var p: Vector3 = points[i]
		for c: Vector4 in colliders:
			var centre := Vector3(c.x, c.y, c.z)
			var off: Vector3 = p - centre
			var dist: float = off.length()
			if dist < c.w:
				p = centre + (off / dist if dist > 1e-6 else Vector3.UP) * c.w
		if p.y < ground_height:
			p.y = ground_height
		points[i] = p
