extends Node2D
## Live: the Workshop's running half. The Workshop tab launches it (play_custom_scene) and talks
## to it over the debugger ("workshop:<name>" messages; the tab's end is addons/workshop/
## bridge.gd). For now it answers pings and shows what the tab has open; WS2 grows it out of the
## playground (loadout, dummies, A/B). Run on its own (F6) it just idles.

const INK: Color = Color("#0b0a12")
const ACCENT: Color = Color("#ffd447")

var _open: String = ""
var _t: float = 0.0
var _label: Label


func _ready() -> void:
	_label = Label.new()
	_label.position = Vector2(24, 20)
	add_child(_label)
	if EngineDebugger.is_active():
		EngineDebugger.register_message_capture("workshop", _on_message)
		EngineDebugger.send_message("workshop:hello", [OS.get_name()])
	_show()


func _exit_tree() -> void:
	if EngineDebugger.is_active() and EngineDebugger.has_capture("workshop"):
		EngineDebugger.unregister_message_capture("workshop")


func _on_message(message: String, data: Array) -> bool:
	match message.trim_prefix("workshop:"):
		"ping":
			EngineDebugger.send_message("workshop:pong", [data[0] if not data.is_empty() else 0,
				Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Engine.get_frames_per_second()])
			return true
		"open":
			_open = String(data[0]) if not data.is_empty() else ""
			_show()
			return true
	return false


func _show() -> void:
	var link: String = "linked to the Workshop" if EngineDebugger.is_active() else "no Workshop link (launch it from the Workshop tab)"
	_label.text = "Live: %s\nOpen in the Workshop: %s" % [link, _open if _open != "" else "nothing"]


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, get_viewport_rect().size), INK)
	var mid: Vector2 = get_viewport_rect().size / 2.0
	draw_arc(mid, 40.0, _t * 3.0, _t * 3.0 + PI * 1.4, 32, ACCENT, 4.0, true)
