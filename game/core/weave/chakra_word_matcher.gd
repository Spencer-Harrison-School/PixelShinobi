class_name ChakraWordMatcher
extends RefCounted
## Pure logic: resolves a finished WeaveResult against the words available to the
## player's active chakra nature (its enhancement word + generic power words).
## No nodes, no scene tree.
##
## Rules (v0.5 / T-084):
## - Empty weave -> Outcome.NONE (no fizzle, no cost).
## - Single weave (RT) -> matches an available word whose `recipe` equals `weave.right`.
## - Twin weave is retired; non-single weaves never match.
## - Anything else -> Outcome.FIZZLE.

enum Outcome { NONE, MATCH, FIZZLE }


class Result:
	extends RefCounted
	var outcome: Outcome = Outcome.NONE
	var word: ChakraWordDef
	var empowered: bool = false

	func _init(p_outcome: Outcome = Outcome.NONE, p_word: ChakraWordDef = null, p_empowered: bool = false) -> void:
		outcome = p_outcome
		word = p_word
		empowered = p_empowered

	func is_match() -> bool:
		return outcome == Outcome.MATCH

	func is_fizzle() -> bool:
		return outcome == Outcome.FIZZLE


## Returns available words for `nature`: matching enhancement words first,
## followed by generic power words (Element.Kind.NONE) and any nature-specific power words.
static func words_for_nature(nature: Nature, library: Array[ChakraWordDef]) -> Array[ChakraWordDef]:
	var enhancements: Array[ChakraWordDef] = []
	var powers: Array[ChakraWordDef] = []
	for w: ChakraWordDef in library:
		if w == null or not w.is_valid():
			continue
		if not w.matches_nature(nature):
			continue
		if w.is_enhancement():
			enhancements.append(w)
		else:
			powers.append(w)
	var out: Array[ChakraWordDef] = []
	out.append_array(enhancements)
	out.append_array(powers)
	return out


static func match_weave(weave: WeaveResult, available: Array[ChakraWordDef]) -> Result:
	if weave == null or weave.is_empty():
		return Result.new(Outcome.NONE)
	if weave.mode != WeaveResult.Mode.SINGLE:
		return Result.new(Outcome.FIZZLE)
	for w: ChakraWordDef in available:
		if w == null or not w.is_valid():
			continue
		if w.recipe == weave.right:
			return Result.new(Outcome.MATCH, w, false)
	return Result.new(Outcome.FIZZLE)


static func recipe_key(w: ChakraWordDef, _twin: bool = false) -> String:
	if w == null:
		return ""
	return Sign.sequence_to_string(w.recipe)
