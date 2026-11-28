class_name TaijutsuSelector
extends RefCounted
## Pure deterministic ranking: compatible stance, distance, recent history, stable id.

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
