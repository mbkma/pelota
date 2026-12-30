## Runs the test suites in tests/suites and ends the game with exit code 1 if a test failed:
##
##     godot --headless --fixed-fps 60 --path . res://tests/test_runner.tscn -- score ball
##
## The names after "--" pick suites (test_score.gd, test_ball.gd) or single tests of them
## ("match.match_on_clay"); without any all are run. With
## --fixed-fps the matches are played as fast as the computer can.
class_name TestRunner
extends Node

const SUITE_DIR: String = "res://tests/suites/"
const SAVE_DIR: String = "user://tests/"

var _errors := ErrorCatcher.new()


func _ready() -> void:
	OS.add_logger(_errors)
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)
	SaveFiles.folder = SAVE_DIR
	TranslationServer.set_locale("en")
	var picked: PackedStringArray = OS.get_cmdline_user_args()
	var failed: int = 0
	var passed: int = 0
	for file_name in ResourceLoader.list_directory(SUITE_DIR):
		var suite_name: String = file_name.get_basename().trim_prefix("test_")
		if file_name.get_extension() != "gd" or not _is_picked(suite_name, picked):
			continue
		var suite: TestSuite = load(SUITE_DIR.path_join(file_name)).new()
		add_child(suite)
		for method in suite.get_script().get_script_method_list():
			var test_name: String = method["name"]
			if not test_name.begins_with("test_"):
				continue
			var label: String = "%s.%s" % [suite_name, test_name.trim_prefix("test_")]
			if not (picked.is_empty() or suite_name in picked or label in picked):
				continue
			if await _run_test(suite, test_name, label):
				passed += 1
			else:
				failed += 1
		suite.queue_free()
	print("%d passed, %d failed" % [passed, failed])
	OS.remove_logger(_errors)
	# Quitting while the debug menu still reads the hardware information does not end the game.
	while DebugMenu.thread.is_alive():
		await get_tree().process_frame
	# A run without tests is a mistake (a misspelled suite), not a success.
	get_tree().quit(0 if failed == 0 and passed > 0 else 1)


## Whether `picked` names the suite or one of its tests ("score", "match.match_on_clay").
static func _is_picked(suite_name: String, picked: PackedStringArray) -> bool:
	if picked.is_empty():
		return true
	for pick in picked:
		if pick.get_slice(".", 0) == suite_name:
			return true
	return false


## Runs one test, prints how it went and returns whether it passed.
func _run_test(suite: TestSuite, test_name: String, label: String) -> bool:
	_errors.take_errors()
	suite.failures = []
	var started: int = Time.get_ticks_msec()
	await suite.before_each()
	await suite.call(test_name)
	await suite.after_each()
	var failures: PackedStringArray = suite.failures + _errors.take_errors()
	var seconds: float = (Time.get_ticks_msec() - started) / 1000.0
	print("%s  %s  (%.1f s)" % ["ok  " if failures.is_empty() else "FAIL", label, seconds])
	for failure in failures:
		print("      ", failure)
	return failures.is_empty()
