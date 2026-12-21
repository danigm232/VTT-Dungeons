extends Logger
var recent := []
var mutex := Mutex.new()

func _log_error(_function: String,file: String,line: int,_code: String,_rationale: String,_editor_notify: bool,error_type: int,_script_backtraces: Array[ScriptBacktrace]) -> void:
	mutex.lock()
	recent.append({"file":file.get_file(),"line":line,"type":error_type,"ms":Time.get_ticks_msec()})
	if recent.size()>8: recent.pop_front()
	mutex.unlock()

func snapshot() -> Array:
	mutex.lock()
	var result := recent.duplicate(true)
	mutex.unlock()
	return result
