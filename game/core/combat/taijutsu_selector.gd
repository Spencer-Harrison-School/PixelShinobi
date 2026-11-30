class_name TaijutsuSelector
extends RefCounted
## Pure chain lookup and shared target assist. Legacy ranking supports other callers.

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
