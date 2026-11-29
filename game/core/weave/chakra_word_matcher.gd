class_name ChakraWordMatcher
extends RefCounted
## Pure logic: resolves a finished WeaveResult against the chakra words available to the
## player's active chakra nature. No nodes, no scene tree.
##
## Rules:
## - Empty weave -> Outcome.NONE (no fizzle, no cost).
## - Single weave (RT) -> matches an available word whose `recipe` equals `weave.right` (empowered = false).
## - Twin weave (LT + RT) -> matches an available word with a `twin_recipe` whose `recipe` equals
##   `weave.right` and `twin_recipe` equals `weave.left` (empowered = true).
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


static func words_for_nature(nature: Nature, library: Array[ChakraWordDef]) -> Array[ChakraWordDef]:
	var out: Array[ChakraWordDef] = []
	if nature == null:
		return out
	for w: ChakraWordDef in library:
		if w != null and w.is_valid() and w.matches_nature(nature):
			out.append(w)
	return out


static func match_weave(weave: WeaveResult, available: Array[ChakraWordDef]) -> Result:
	if weave == null or weave.is_empty():
		return Result.new(Outcome.NONE)
	var twin: bool = weave.mode == WeaveResult.Mode.TWIN
	for w: ChakraWordDef in available:
		if w == null or not w.is_valid():
			continue
		if w.recipe != weave.right:
			continue
		if twin:
			if not w.has_twin_recipe() or w.twin_recipe != weave.left:
				continue
			return Result.new(Outcome.MATCH, w, true)
		return Result.new(Outcome.MATCH, w, false)
	return Result.new(Outcome.FIZZLE)


static func recipe_key(w: ChakraWordDef, twin: bool = false) -> String:
	if w == null:
		return ""
	if twin:
		return "%s|%s" % [Sign.sequence_to_string(w.recipe), Sign.sequence_to_string(w.twin_recipe)]
	return "%s|" % Sign.sequence_to_string(w.recipe)
