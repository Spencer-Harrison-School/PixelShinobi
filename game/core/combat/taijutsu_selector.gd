class_name TaijutsuSelector
extends RefCounted
## Pure chain lookup, shared target assist (T-065) and target lock (T-110). Legacy ranking supports other callers.

static func chain_move(style: TaijutsuStyle, position: int) -> TaijutsuMove:
	if style == null or style.moves.is_empty():
		return null
	return style.moves[posmod(position, style.moves.size())]


static func choose(style: TaijutsuStyle, input: TaijutsuStyle.ComboInput,
		stance: StringName = &"neutral", distance: float = -1.0,
		history: Array[StringName] = []) -> TaijutsuMove:
	if style == null:
		return null
	var best: TaijutsuMove
	var best_gap: float = INF
	var best_recent: int = 2147483647
	for move: TaijutsuMove in style.moves:
		if move == null or move.input != input or not move.entry_stances.has(stance):
			continue
		var gap: float = 0.0
		if distance >= 0.0 and is_finite(distance):
			gap = maxf(move.preferred_distance.x - distance, maxf(distance - move.preferred_distance.y, 0.0))
		var recent: int = 0
		for i: int in history.size():
			if history[i] == move.id:
				recent += i + 1
		if best == null or gap < best_gap - 0.0001 or (is_equal_approx(gap, best_gap) and (recent < best_recent or (recent == best_recent and String(move.id) < String(best.id)))):
			best = move
			best_gap = gap
			best_recent = recent
	return best


## T-065: index of the best assist target, or -1. Only targets inside the cone and range count;
## the closest to the requested direction wins, with distance breaking near-ties, so a
## deliberate aim at a farther enemy is kept over a nearer one off to the side.
static func assist_target(origin: Vector3, requested: Vector3, targets: Array[Vector3],
		cone_degrees: float, max_range: float) -> int:
	var aim: Vector3 = Vector3(requested.x, 0.0, requested.z)
	if aim.is_zero_approx() or cone_degrees <= 0.0 or max_range <= 0.0:
		return -1
	aim = aim.normalized()
	var cone: float = deg_to_rad(cone_degrees)
	var best: int = -1
	var best_score: float = INF
	for i: int in targets.size():
		var offset: Vector3 = Vector3(targets[i].x - origin.x, 0.0, targets[i].z - origin.z)
		var distance: float = offset.length()
		if distance < 0.001 or distance > max_range:
			continue
		var angle: float = aim.angle_to(offset / distance)
		if angle > cone:
			continue
		var score: float = angle / cone + 0.25 * distance / max_range
		if score < best_score:
			best_score = score
			best = i
	return best


## T-065: the requested strike direction turned toward the target by `strength` (0 = off,
## 1 = full snap). Pure: no nodes.
static func assist_direction(origin: Vector3, requested: Vector3, target: Vector3, strength: float) -> Vector3:
	var aim: Vector3 = Vector3(requested.x, 0.0, requested.z)
	aim = aim.normalized() if not aim.is_zero_approx() else Vector3.FORWARD
	var to_target: Vector3 = Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	if to_target.is_zero_approx() or strength <= 0.0:
		return aim
	var angle: float = aim.signed_angle_to(to_target.normalized(), Vector3.UP)
	return aim.rotated(Vector3.UP, angle * clampf(strength, 0.0, 1.0)).normalized()


## T-065: extra startup travel (meters, may be negative) so the move's primary hitbox lands
## on a target `distance` away. Clamped to the move's magnetism (scaled by strength) and to
## its own startup step, so it never adds a dash and never runs backwards. Zero for moves
## that don't step forward.
static func magnetism_pull(move: TaijutsuMove, distance: float, strength: float = 1.0) -> float:
	if move == null or not is_finite(distance) or strength <= 0.0:
		return 0.0
	var step: float = move.startup_travel()
	if step <= 0.001:
		return 0.0
	var limit: float = minf(maxf(0.0, move.magnetism) * clampf(strength, 0.0, 1.0), step)
	return clampf(distance - move.strike_reach(), -limit, limit)


## T-110: equal-distance window (meters) inside which a lock tie falls to the smaller angle.
const LOCK_TIE_DISTANCE: float = 0.001


## T-110: index of the nearest enemy in a strike's lock zones, or -1 for none. A target is
## eligible inside the front cone (`cone_degrees` total, centered on `requested`) out to
## `max_range`, or in any direction within `inner_fraction * max_range`. Distance is horizontal,
## center to center, and both edges are inclusive. The nearest eligible target wins; angle never
## outranks distance. Ties (within LOCK_TIE_DISTANCE) go to the smaller angle from `requested`,
## then to the lower index. `is_clear(index) -> bool`, when given, rejects blocked or
## untargetable candidates; it is only asked about targets already in the zones, nearest first.
static func lock_target(origin: Vector3, requested: Vector3, targets: Array[Vector3],
		max_range: float, cone_degrees: float, inner_fraction: float,
		is_clear: Callable = Callable()) -> int:
	if max_range <= 0.0 or not is_finite(max_range):
		return -1
	var aim: Vector3 = Vector3(requested.x, 0.0, requested.z)
	aim = aim.normalized() if not aim.is_zero_approx() else Vector3.FORWARD
	var half_cone: float = deg_to_rad(clampf(cone_degrees, 0.0, 360.0) * 0.5)
	var inner: float = max_range * clampf(inner_fraction, 0.0, 1.0)
	var candidates: Array[Vector3] = [] # x = distance, y = angle, z = index
	for i: int in targets.size():
		if not targets[i].is_finite():
			continue
		var offset: Vector3 = Vector3(targets[i].x - origin.x, 0.0, targets[i].z - origin.z)
		var distance: float = offset.length()
		if distance > max_range + 0.0001:
			continue
		var angle: float = 0.0 if distance < 0.001 else aim.angle_to(offset / distance)
		if distance > inner + 0.0001 and angle > half_cone + 0.0001:
			continue
		candidates.append(Vector3(distance, angle, i))
	candidates.sort_custom(func(a: Vector3, b: Vector3) -> bool:
		if absf(a.x - b.x) > LOCK_TIE_DISTANCE:
			return a.x < b.x
		if absf(a.y - b.y) > 0.00001:
			return a.y < b.y
		return a.z < b.z)
	for candidate: Vector3 in candidates:
		var index: int = int(candidate.z)
		if not is_clear.is_valid() or bool(is_clear.call(index)):
			return index
	return -1


## T-110: the startup pull for a strike whose air pressure carries its reach. The step only
## adjusts to land the limb on a target the step itself can reach; a target farther out gets no
## pull, so extra reach never comes from hidden movement toward the enemy.
static func pressure_pull(move: TaijutsuMove, distance: float, strength: float = 1.0) -> float:
	var pull: float = magnetism_pull(move, distance, strength)
	if pull > 0.0 and distance - move.strike_reach() > pull + 0.0001:
		return 0.0
	return pull
