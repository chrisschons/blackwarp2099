@tool
extends EditorPlugin
## Adds the World tab next to 2D, Script and AssetLib (see world_view.gd for what it does).

const VIEW: Script = preload("res://addons/world_editor/world_view.gd")

var _view: Control


func _enter_tree() -> void:
	_view = VIEW.new()
	_view.name = "World"
	_view.visible = false
	EditorInterface.get_editor_main_screen().add_child(_view)


func _exit_tree() -> void:
	if _view != null:
		_view.queue_free()
		_view = null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _view != null:
		_view.visible = visible


func _get_plugin_name() -> String:
	return "World"


func _get_plugin_icon() -> Texture2D:
	return EditorInterface.get_editor_theme().get_icon(&"GraphEdit", &"EditorIcons")
