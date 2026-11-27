extends GutTest
## JutsuMatcher: signs + carried jutsu -> match, fizzle or nothing.

const U := Sign.UP
const R := Sign.RIGHT
const D := Sign.DOWN
const L := Sign.LEFT

var bullet: JutsuDef
var wall: JutsuDef
var eruption: JutsuDef


func before_each() -> void:
	bullet = _jutsu(&"bullet", [U, R])
	wall = _jutsu(&"wall", [D, D, L])
	eruption = _jutsu(&"eruption", [U, U], [D, D])


func _jutsu(id: StringName, right: Array[int], left: Array[int] = []) -> JutsuDef:
	var j := JutsuDef.new()
	j.id = id
	j.recipe = right
	j.twin_recipe = left
	return j


func _single(signs: Array[int]) -> WeaveResult:
	var w := WeaveResult.new()
	w.mode = WeaveResult.Mode.SINGLE
	w.right = signs
	return w


func _twin(left: Array[int], right: Array[int]) -> WeaveResult:
	var w := WeaveResult.new()
	w.mode = WeaveResult.Mode.TWIN
	w.left = left
	w.right = right
	return w


func _carried(list: Array) -> Array[JutsuDef]:
	var out: Array[JutsuDef] = []
	out.assign(list)
	return out


func test_exact_match() -> void:
	var r := JutsuMatcher.match_weave(_single([D, D, L]), _carried([bullet, wall]))
	assert_true(r.is_match())
	assert_eq(r.jutsu, wall)


func test_wrong_sequence_fizzles() -> void:
	var r := JutsuMatcher.match_weave(_single([U, L]), _carried([bullet, wall]))
	assert_true(r.is_fizzle())
	assert_null(r.jutsu)


func test_prefix_or_extra_signs_fizzle() -> void:
	assert_true(JutsuMatcher.match_weave(_single([D, D]), _carried([wall])).is_fizzle())
	assert_true(JutsuMatcher.match_weave(_single([U, R, R]), _carried([bullet])).is_fizzle())


func test_empty_weave_does_nothing() -> void:
	var r := JutsuMatcher.match_weave(WeaveResult.new(), _carried([bullet]))
	assert_eq(r.outcome, JutsuMatcher.Outcome.NONE)
	assert_eq(JutsuMatcher.match_weave(null, _carried([bullet])).outcome, JutsuMatcher.Outcome.NONE)
	var empty_twin := _twin([], [])
	assert_eq(JutsuMatcher.match_weave(empty_twin, _carried([eruption])).outcome,
			JutsuMatcher.Outcome.NONE)


func test_recipe_of_uncarried_jutsu_fizzles() -> void:
	var r := JutsuMatcher.match_weave(_single([U, R]), _carried([wall]))
	assert_true(r.is_fizzle())


func test_nothing_carried_fizzles() -> void:
	assert_true(JutsuMatcher.match_weave(_single([U, R]), _carried([])).is_fizzle())


func test_twin_weave_matches_forbidden() -> void:
	var r := JutsuMatcher.match_weave(_twin([D, D], [U, U]), _carried([bullet, eruption]))
	assert_true(r.is_match())
	assert_eq(r.jutsu, eruption)


func test_twin_weave_mismatch_fizzles() -> void:
	var carried := _carried([bullet, eruption])
	assert_true(JutsuMatcher.match_weave(_twin([D, L], [U, U]), carried).is_fizzle(), "left wrong")
	assert_true(JutsuMatcher.match_weave(_twin([D, D], [U, R]), carried).is_fizzle(), "right wrong")
	assert_true(JutsuMatcher.match_weave(_twin([U, U], [D, D]), carried).is_fizzle(), "hands swapped")


func test_twin_weave_never_matches_single_jutsu() -> void:
	var r := JutsuMatcher.match_weave(_twin([], [U, R]), _carried([bullet]))
	assert_true(r.is_fizzle())


func test_single_weave_never_matches_forbidden() -> void:
	var r := JutsuMatcher.match_weave(_single([U, U]), _carried([eruption]))
	assert_true(r.is_fizzle())


func test_null_entries_are_skipped() -> void:
	var r := JutsuMatcher.match_weave(_single([U, R]), _carried([null, bullet]))
	assert_eq(r.jutsu, bullet)
