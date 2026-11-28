@tool
extends VBoxContainer
## A workspace: what the Workshop shows for one open item. Empty for every kind in WS1 (a heading
## and what's coming); WS2–WS6 give weapons, effects, enemies and rigs their own. Its actions go in
## the work area's toolbar (fill_toolbar; WS-R1), not in the workspace.

const ICONS: Script = preload("res://addons/workshop/icons.gd")
const DIM: Color = Color("#9a92ae")
const COMING: Dictionary = {
	&"projectiles": "Drag the points. Double-click an edge to add one, right-click a point to remove it.",
	&"enemies": "Drag the rings: body radius, bite reach, sight. Spawn some in Demo; changes reach them as you make them.",
	&"rigs": "Opens its scene in the editor; every change goes through it (Ctrl+Z works, Save saves the scene).",
	&"statuses": "Plain fields: the inspector beside this.",
	&"relics": "Plain fields: the inspector beside this.",
	&"waves": "Plain fields: the inspector beside this.",
	&"things": "Plain fields: the inspector beside this.",
	&"atmospheres": "A time-of-day preset (haze, light, sky). Drag it onto an area's atmosphere to try it; edits show live in open areas.",
}

var path: String = ""
## The Workshop tab (workshop_view.gd): its inspector, Demo and the bench settings.
var view: Control


func _ready() -> void:
	add_theme_constant_override(&"separation", 10)
	# No title row: the tab and the inspector's heading already name the item.
	var kind: StringName = WorkshopLibrary.kind_of(path)
	if COMING.has(kind):
		var note: Label = Label.new()
		note.text = COMING[kind]
		note.modulate = DIM
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(note)


## This kind's actions in the work area's toolbar (subclasses add theirs, then call this).
func fill_toolbar(bar: HBoxContainer) -> void:
	if WorkshopLibrary.kind_of(path) == &"rigs":
		_button(bar, "Open scene", "open", func() -> void: EditorInterface.open_scene_from_path(path))
	_button(bar, "", "search", func() -> void: EditorInterface.select_file(path), "Show in FileSystem")


func _button(parent: Control, text: String, icon: String, f: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.icon = ICONS.get_icon(icon)
	b.pressed.connect(f)
	parent.add_child(b)
	return b
