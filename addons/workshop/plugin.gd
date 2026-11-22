@tool
extends EditorPlugin
## Adds the Workshop tab next to 2D, Script, World and AssetLib (see workshop_view.gd), and the
## debugger bridge that talks to Demo (bridge.gd).

const VIEW: Script = preload("res://addons/workshop/workshop_view.gd")
const BRIDGE: Script = preload("res://addons/workshop/bridge.gd")

var _view: Control
var _bridge: EditorDebuggerPlugin


func _enter_tree() -> void:
	_bridge = BRIDGE.new()
	add_debugger_plugin(_bridge)
	_view = VIEW.new()
	_view.name = "Workshop"
	_view.visible = false
	_view.set(&"bridge", _bridge)
	EditorInterface.get_editor_main_screen().add_child(_view)


func _exit_tree() -> void:
	if _bridge != null:
		remove_debugger_plugin(_bridge)
		_bridge = null
	if _view != null:
		_view.queue_free()
		_view = null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _view != null:
		_view.visible = visible


func _get_plugin_name() -> String:
	return "Workshop"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"Tools", &"EditorIcons")
