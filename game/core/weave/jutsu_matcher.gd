class_name JutsuMatcher
extends RefCounted
## Pure logic: a finished weave plus the jutsu the player carries gives a match, a fizzle, or
## nothing. No nodes, no scene tree. See docs/design/01-combat-and-magic.md §5.
##
## Rules:
## - An empty weave (no signs in either hand) does nothing: no fizzle, no cost.
## - A single weave matches a carried non-forbidden jutsu whose recipe equals the right hand.
## - A twin weave matches a carried forbidden jutsu whose recipe equals the right hand and
##   whose twin_recipe equals the left hand.
## - Anything else fizzles (the caller charges the small fizzle cost).

enum Outcome { NONE, MATCH, FIZZLE }


class Result:
	extends RefCounted
	var outcome: Outcome = Outcome.NONE
	## The matched jutsu, or null unless outcome is MATCH.
	var jutsu: JutsuDef

	func _init(p_outcome: Outcome = Outcome.NONE, p_jutsu: JutsuDef = null) -> void:
		outcome = p_outcome
		jutsu = p_jutsu

	func is_match() -> bool:
		return outcome == Outcome.MATCH

	func is_fizzle() -> bool:
		return outcome == Outcome.FIZZLE


static func match_weave(weave: WeaveResult, carried: Array[JutsuDef]) -> Result:
	if weave == null or weave.is_empty():
		return Result.new(Outcome.NONE)
	var twin: bool = weave.mode == WeaveResult.Mode.TWIN
	for j: JutsuDef in carried:
		if j == null or j.is_forbidden() != twin:
			continue
		if j.recipe != weave.right:
			continue
		if twin and j.twin_recipe != weave.left:
			continue
		return Result.new(Outcome.MATCH, j)
	return Result.new(Outcome.FIZZLE)


## A key that identifies a jutsu's full recipe (both hands). Two jutsu with the same key
## collide; the library test uses this.
static func recipe_key(j: JutsuDef) -> String:
	var right: Array[int] = j.recipe
	var left: Array[int] = j.twin_recipe
	return "%s|%s" % [Sign.sequence_to_string(right), Sign.sequence_to_string(left)]
