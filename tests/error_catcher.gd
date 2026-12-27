## Collects the errors the engine and the scripts report while a test runs.
class_name ErrorCatcher
extends Logger

## Errors that say nothing about the game: the headless renderer has no materials.
const IGNORED: PackedStringArray = ['"material" is null']

var _errors: PackedStringArray = []
var _mutex := Mutex.new()


func _log_error(
	function: String,
	file: String,
	line: int,
	code: String,
	rationale: String,
	_editor_notify: bool,
	error_type: int,
	_script_backtraces: Array[ScriptBacktrace]
) -> void:
	if error_type == ERROR_TYPE_WARNING:
		return
	var text: String = rationale if not rationale.is_empty() else code
	for ignored in IGNORED:
		if ignored in text or ignored in code:
			return
	_mutex.lock()
	_errors.append("%s (%s:%d, %s)" % [text, file, line, function])
	_mutex.unlock()


## The errors since the last call.
func take_errors() -> PackedStringArray:
	_mutex.lock()
	var taken: PackedStringArray = _errors
	_errors = []
	_mutex.unlock()
	return taken
