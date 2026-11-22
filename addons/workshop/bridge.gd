@tool
extends EditorDebuggerPlugin
## The editor end of the Demo link (WS0): messages are "workshop:<name>" both ways. Demo's end
## is tools/workshop/demo.gd.

signal got(message: String, data: Array)
signal running_changed(on: bool)

const PREFIX: String = "workshop"


func _has_capture(capture: String) -> bool:
	return capture == PREFIX


func _capture(message: String, data: Array, _session_id: int) -> bool:
	got.emit(message.trim_prefix(PREFIX + ":"), data)
	return true


func _setup_session(session_id: int) -> void:
	var s: EditorDebuggerSession = get_session(session_id)
	s.started.connect(func() -> void: running_changed.emit(true))
	s.stopped.connect(func() -> void: running_changed.emit(false))


## Sends to every running session; false when nothing is running.
func send(message: String, data: Array = []) -> bool:
	var sent: bool = false
	for s: EditorDebuggerSession in get_sessions():
		if s.is_active():
			s.send_message("%s:%s" % [PREFIX, message], data)
			sent = true
	return sent
