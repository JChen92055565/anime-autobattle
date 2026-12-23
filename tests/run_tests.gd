extends Node
## Runs every automatic test and prints what broke. How to use it and how to add
## tests: docs/TESTING.md.
##   godot --headless --path . --fixed-fps 60 res://tests/run_tests.tscn -- --test [--only=gear]
## It finds the tests by itself: every function starting with "test_" in every
## tests/test_*.gd file (except test_case.gd, the base they build on).

const FOLDER := "res://tests"
## Tests never touch the real save, also when this scene is started from the editor.
const SAVE := "user://save_unit_tests.json"
## A test that is still busy after this many frames counts as failed (5 minutes of fighting).
const FRAME_LIMIT := 18000

var _errors := ErrorCatcher.new()
## The test function returned. Stays false if an error stopped it halfway.
var _returned := false
var _passed := 0
## "file > test: what went wrong"
var _failures: Array[String] = []


func _ready() -> void:
	Game._save_path = SAVE
	OS.add_logger(_errors)
	var only := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	for file in DirAccess.get_files_at(FOLDER):
		if file.begins_with("test_") and file.ends_with(".gd") and file != "test_case.gd" and (only == "" or file.contains(only)):
			await _run_file(file)
	_finish()


func _run_file(file: String) -> void:
	var script: GDScript = load(FOLDER + "/" + file)
	if script == null or not script.can_instantiate():
		_failures.append("%s: the file has a mistake in its code and can't run" % file)
		return
	var before := _failures.size()
	var ran := 0
	for method in script.get_script_method_list():
		if method["name"].begins_with("test_"):
			ran += 1
			await _run_test(script, file, method["name"])
	print("%s  %s (%d tests)" % ["ok    " if _failures.size() == before else "FAILED", file, ran])


## Each test gets a brand new game and its own copy of the test file.
func _run_test(script: GDScript, file: String, test_name: String) -> void:
	_fresh_game(test_name)
	_errors.take()
	var test: TestCase = script.new()
	add_child(test)
	_returned = false
	_call_test(test, test_name)
	var frames := 0
	while not _returned and frames < FRAME_LIMIT and (test.errors_allowed or _errors.is_empty()):
		await get_tree().process_frame
		frames += 1

	var problems := test.problems.duplicate()
	var allowed := test.errors_allowed
	var checks := test.checks
	test.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	var errors := _errors.take()
	Engine.print_error_messages = true
	if not allowed:
		problems.append_array(errors)
	if not _returned and errors.is_empty():
		problems.append("never finished")
	elif checks == 0 and problems.is_empty():
		problems.append("checked nothing")
	for text in problems:
		_failures.append("%s > %s: %s" % [file, test_name, text])
	if problems.is_empty():
		_passed += 1


func _call_test(test: TestCase, test_name: String) -> void:
	await test.call(test_name)
	_returned = true


## The same test always gets the same "random" numbers, so it can't fail by bad luck.
func _fresh_game(test_name: String) -> void:
	seed(hash(test_name))
	Engine.time_scale = 1.0
	Game.settings = Game._default_settings()
	Game.offline_gold_earned = 0
	Game.offline_seconds = 0
	Game._delete_save()
	Game._new_game()


func _finish() -> void:
	OS.remove_logger(_errors)
	for ending in ["", ".backup", ".damaged", ".new"]:
		if FileAccess.file_exists(SAVE + ending):
			DirAccess.remove_absolute(SAVE + ending)
	Game._save_waiting = false  # don't write it again on the way out
	if _failures.is_empty() and _passed > 0:
		print("\nALL TESTS PASSED (%d)" % _passed)
		get_tree().quit(0)
		return
	if _passed == 0 and _failures.is_empty():
		_failures.append("no tests found")
	print("\nTESTS FAILED: %d passed, %d problems" % [_passed, _failures.size()])
	for text in _failures:
		print("  " + text)
	get_tree().quit(1)


## Collects the red error messages Godot prints, so a test that causes one fails.
class ErrorCatcher extends Logger:
	var _found: Array[String] = []
	var _lock := Mutex.new()  # Godot may report errors from other threads

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		var where := "%s:%d in %s" % [file, line, function]
		for trace in backtraces:
			if trace.get_frame_count() > 0:
				where = "%s:%d in %s" % [trace.get_frame_file(0), trace.get_frame_line(0), trace.get_frame_function(0)]
				break
		_lock.lock()
		_found.append("error: %s (%s)" % [rationale if rationale != "" else code, where])
		_lock.unlock()

	func is_empty() -> bool:
		return _found.is_empty()

	## Returns the errors so far and forgets them.
	func take() -> Array[String]:
		_lock.lock()
		var out := _found.duplicate()
		_found.clear()
		_lock.unlock()
		return out
