class_name ChakraWordState
extends RefCounted
## Pure runtime state for v0.5's three woven word slots (T-084):
## - 1 enhancement slot with a 30 s timer (re-weaving refreshes the timer);
## - 2 power-word slots (stored until the next jutsu uses up both at once;
##   weaving a new power word when full replaces the oldest).
## Death or a nature change clears all three slots.
## Owned by PlayerController; T-085 reads is_active() / enhancement_word(),
## and T-086 consumes power words through JutsuCast.

const MAX_POWER_WORDS := 2

signal changed(word: ChakraWordDef, empowered: bool, remaining: float, duration: float)
signal activated(word: ChakraWordDef, empowered: bool)
signal expired(word: ChakraWordDef)
signal power_words_changed(power_words: Array[ChakraWordDef])

## Upper cap on combined/doubled power-word multipliers (also capped per ChakraWordDef).
@export var max_power_word_multiplier: float = 2.0

## Active enhancement slot.
var active_word: ChakraWordDef
var nature: Nature
## Legacy field kept false in v0.5 (twin weave is retired).
var empowered: bool = false
var remaining: float = 0.0
var duration: float = 0.0

## Stored power-word slots, ordered oldest -> newest (max MAX_POWER_WORDS).
var _power_words: Array[ChakraWordDef] = []


func is_enhancement_active() -> bool:
	return remaining > 0.0 and active_word != null and nature != null


## Alias for T-085 and existing callers checking if the enhancement is active.
func is_active() -> bool:
	return is_enhancement_active()


func enhancement_word() -> ChakraWordDef:
	return active_word if is_enhancement_active() else null


func power_words() -> Array[ChakraWordDef]:
	return _power_words.duplicate()


func power_word_count() -> int:
	return _power_words.size()


func has_power_words() -> bool:
	return not _power_words.is_empty()


func activate(p_word: ChakraWordDef, p_nature: Nature, _p_empowered: bool = false) -> bool:
	if p_word == null or not p_word.is_valid():
		return false
	if p_word.is_enhancement():
		if p_nature == null or not p_word.matches_nature(p_nature):
			return false
		active_word = p_word
		nature = p_nature
		empowered = false
		duration = p_word.duration
		remaining = duration
		activated.emit(active_word, false)
		changed.emit(active_word, false, remaining, duration)
		return true
	if p_word.is_power_word():
		if p_word.nature_element != Element.Kind.NONE and not p_word.matches_nature(p_nature):
			return false
		if _power_words.size() >= MAX_POWER_WORDS:
			_power_words.pop_front()
		_power_words.append(p_word)
		activated.emit(p_word, false)
		power_words_changed.emit(_power_words.duplicate())
		return true
	return false


## Uses up all stored power words and returns them for a jutsu cast.
## Does not affect the active enhancement slot.
func consume_power_words() -> Array[ChakraWordDef]:
	var consumed: Array[ChakraWordDef] = _power_words.duplicate()
	if not _power_words.is_empty():
		_power_words.clear()
		power_words_changed.emit(_power_words.duplicate())
	return consumed


## Computes combined damage and range multipliers for a list of power words.
## Doubling the same word applies double bonus strength, capped by both the word's
## exported cap and max_cap.
static func compute_multipliers(words: Array[ChakraWordDef], max_cap: float = 2.0) -> Dictionary:
	var dmg_bonus: float = 0.0
	var rng_bonus: float = 0.0
	var dmg_cap: float = maxf(1.0, max_cap)
	var rng_cap: float = maxf(1.0, max_cap)
	for w: ChakraWordDef in words:
		if w == null or not w.is_power_word():
			continue
		if w.damage_multiplier > 1.0:
			dmg_bonus += (w.damage_multiplier - 1.0)
			dmg_cap = minf(dmg_cap, maxf(1.0, w.max_damage_multiplier))
		if w.range_multiplier > 1.0:
			rng_bonus += (w.range_multiplier - 1.0)
			rng_cap = minf(rng_cap, maxf(1.0, w.max_range_multiplier))
	return {
		"damage": minf(1.0 + dmg_bonus, dmg_cap),
		"range": minf(1.0 + rng_bonus, rng_cap),
	}


func power_damage_multiplier() -> float:
	return float(compute_multipliers(_power_words, max_power_word_multiplier)["damage"])


func power_range_multiplier() -> float:
	return float(compute_multipliers(_power_words, max_power_word_multiplier)["range"])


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
	changed.emit(active_word, false, remaining, duration)


func clear() -> void:
	var was_active: bool = active_word != null or remaining > 0.0
	var had_power: bool = not _power_words.is_empty()
	active_word = null
	nature = null
	empowered = false
	remaining = 0.0
	duration = 0.0
	_power_words.clear()
	if was_active:
		changed.emit(null, false, 0.0, 0.0)
	if had_power:
		power_words_changed.emit(_power_words.duplicate())
