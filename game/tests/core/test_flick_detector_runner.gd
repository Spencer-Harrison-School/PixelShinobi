extends GutTest
## Include T-004's standalone deterministic checks in the shared GUT command.


func test_flick_detector_checks_pass() -> void:
	var output: Array = []
	var exit_code: int = OS.execute(OS.get_executable_path(), PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
		"--script", "res://tests/core/flick_detector_test.gd"
	]), output, true)
	assert_eq(exit_code, 0, "Controller checks failed: %s" % "\n".join(output))
