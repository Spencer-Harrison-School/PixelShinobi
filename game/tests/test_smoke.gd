extends GutTest


func test_headless_runner_loads_project() -> void:
	assert_eq(ProjectSettings.get_setting("application/config/name"), "Pixel Mages")
