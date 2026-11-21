extends Node2D
## WS0 spike: the scene the Spike tab launches. Answers "spike:ping" with its frame time and
## draws a dot for each "spike:spawn". Without the editor's debugger it just runs.

var _log: Array[String] = []
var _dots: Array[Vector2] = []
var _t: float = 0.0
var _label: Label


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(16, 16)
	add_child(_label)
	if EngineDebugger.is_active():
		EngineDebugger.register_message_capture("spike", _on_message)
		EngineDebugger.send_message("spike:hello", [OS.get_name(), DisplayServer.get_name()])
		_note("debugger link on")
	else:
		_note("no debugger (run from the Spike tab)")


func _exit_tree() -> void:
	if EngineDebugger.is_active() and EngineDebugger.has_capture("spike"):
		EngineDebugger.unregister_message_capture("spike")


func _on_message(message: String, data: Array) -> bool:
	var m: String = message.trim_prefix("spike:")
	match m:
		"ping":
			_note("ping %s" % [data])
			EngineDebugger.send_message("spike:pong", [data[0] if not data.is_empty() else 0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Engine.get_frames_per_second(),
				Engine.get_frames_drawn()])
			return true
		"spawn":
			var at: Vector2 = data[0] if not data.is_empty() and data[0] is Vector2 else Vector2(640, 360)
			_dots.append(at)
			_note("spawn at %s" % at)
			EngineDebugger.send_message("spike:spawned", [_dots.size()])
			return true
	return false


func _note(s: String) -> void:
	_log.append(s)
	if _log.size() > 8:
		_log.pop_front()
	_label.text = "Workshop spike: Live\n" + "\n".join(_log)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), Color("#0b0a12"))
	draw_circle(Vector2(640, 360) + Vector2.from_angle(_t * 2.0) * 120.0, 10.0, Color("#ffd447"))
	for p: Vector2 in _dots:
		draw_circle(p, 14.0, Color("#ff5a3d"))
