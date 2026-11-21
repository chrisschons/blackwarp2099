@tool
extends EditorDebuggerPlugin
## WS0 spike: the editor end of the Live link. Messages are "spike:<name>" both ways.

signal got(message: String, data: Array)

const PREFIX: String = "spike"


func _has_capture(capture: String) -> bool:
	return capture == PREFIX


func _capture(message: String, data: Array, _session_id: int) -> bool:
	got.emit(message.trim_prefix(PREFIX + ":"), data)
	return true


## Sends to every running session; false when nothing is running.
func send(message: String, data: Array = []) -> bool:
	var sent: bool = false
	for s: EditorDebuggerSession in get_sessions():
		if s.is_active():
			s.send_message("%s:%s" % [PREFIX, message], data)
			sent = true
	return sent
