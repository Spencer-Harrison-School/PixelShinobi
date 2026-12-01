extends GutTest
## The jutsu library in data/jutsu/: every recipe is valid and unique (decision #30).

const JUTSU_DIR := "res://data/jutsu/"


func _library() -> Array[JutsuDef]:
	var out: Array[JutsuDef] = []
	for file: String in ResourceLoader.list_directory(JUTSU_DIR):
		if not file.ends_with(".tres"):
			continue
		var j := load(JUTSU_DIR + file) as JutsuDef
		assert_not_null(j, "%s is a JutsuDef" % file)
		if j:
			out.append(j)
	return out


func test_library_is_not_empty() -> void:
	assert_gt(_library().size(), 0)


func test_every_recipe_is_unique() -> void:
	var seen: Dictionary[String, StringName] = {}
	for j: JutsuDef in _library():
		if j.recipe.is_empty() and j.twin_recipe.is_empty():
			continue
		var key := JutsuMatcher.recipe_key(j)
		assert_false(seen.has(key), "%s reuses the recipe of %s (%s)" % [j.id, seen.get(key), key])
		seen[key] = j.id


func test_recipes_use_valid_signs() -> void:
	for j: JutsuDef in _library():
		if j.recipe.is_empty() and j.twin_recipe.is_empty():
			continue
		for s: int in j.recipe + j.twin_recipe:
			assert_true(s >= Sign.UP and s <= Sign.LEFT, "%s: sign %d is a cardinal" % [j.id, s])


func test_ids_are_unique() -> void:
	var ids: Dictionary[StringName, bool] = {}
	for j: JutsuDef in _library():
		assert_false(ids.has(j.id), "duplicate id %s" % j.id)
		ids[j.id] = true
