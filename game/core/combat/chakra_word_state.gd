class_name ChakraWordState
extends RefCounted
## Pure runtime state for the player's currently active woven Chakra Word buff.
## Owned by PlayerController; presentation and combat helpers read this state.

signal changed(word: ChakraWordDef, empowered: bool, remaining: float, duration: float)
signal activated(word: ChakraWordDef, empowered: bool)
signal expired(word: ChakraWordDef)

var active_word: ChakraWordDef
var nature: Nature
var empowered: bool = false
var remaining: float = 0.0
var duration: float = 0.0


func is_active() -> bool:
	return remaining > 0.0 and active_word != null and nature != null


func power_scale() -> float:
	if not is_active():
		return 1.0
	return active_word.scale_for(empowered)


func activate(p_word: ChakraWordDef, p_nature: Nature, p_empowered: bool = false) -> bool:
	if p_word == null or not p_word.is_valid() or p_nature == null:
		return false
	if not p_word.matches_nature(p_nature):
		return false
	active_word = p_word
	nature = p_nature
	empowered = p_empowered
	duration = p_word.duration_for(p_empowered)
	remaining = duration
	activated.emit(active_word, empowered)
	changed.emit(active_word, empowered, remaining, duration)
	return true


func advance(delta: float) -> void:
	if not is_finite(delta) or delta <= 0.0 or remaining <= 0.0:
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0:
		var finished: ChakraWordDef = active_word
		active_word = null
		nature = null
		empowered = false
		duration = 0.0
		changed.emit(null, false, 0.0, 0.0)
		if finished != null:
			expired.emit(finished)
		return
	changed.emit(active_word, empowered, remaining, duration)


func clear() -> void:
	var was_active: bool = active_word != null or remaining > 0.0
	active_word = null
	nature = null
	empowered = false
	remaining = 0.0
	duration = 0.0
	if was_active:
		changed.emit(null, false, 0.0, 0.0)


func move_speed_multiplier() -> float:
	if not is_active() or active_word.buff_kind != ChakraWordDef.BuffKind.LIGHTNING_SPEED_ARC:
		return 1.0
	var bonus: float = (active_word.move_speed_multiplier - 1.0) * power_scale()
	return 1.0 + maxf(0.0, bonus)


func attack_speed_multiplier() -> float:
	if not is_active() or active_word.buff_kind != ChakraWordDef.BuffKind.LIGHTNING_SPEED_ARC:
		return 1.0
	var bonus: float = (active_word.attack_speed_multiplier - 1.0) * power_scale()
	return 1.0 + maxf(0.0, bonus)


func damage_taken_multiplier() -> float:
	if not is_active() or active_word.buff_kind != ChakraWordDef.BuffKind.EARTH_DURABILITY_KNOCKBACK:
		return 1.0
	var reduction: float = clampf(active_word.damage_reduction * (1.25 if empowered else 1.0), 0.0, 0.75)
	return 1.0 - reduction


func has_poise_armor() -> bool:
	return is_active() and active_word.buff_kind == ChakraWordDef.BuffKind.EARTH_DURABILITY_KNOCKBACK and active_word.poise_armor


func knockback_bonus() -> float:
	if not is_active() or active_word.buff_kind != ChakraWordDef.BuffKind.EARTH_DURABILITY_KNOCKBACK:
		return 0.0
	return active_word.knockback_bonus * power_scale()
