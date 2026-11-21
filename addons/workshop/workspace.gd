@tool
extends VBoxContainer
## A workspace: what the Workshop shows for one open item. Empty for every kind in WS1 (a heading
## and what's coming); WS2–WS6 give weapons, effects, enemies and rigs their own.

const ICONS: Script = preload("res://addons/workshop/icons.gd")
const DIM: Color = Color("#9a92ae")
const COMING: Dictionary = {
	&"weapons": "The bench: Bench in Live fires it at a dummy row; A/B puts a second version beside it.",
	&"projectiles": "Drag the points. Double-click an edge to add one, right-click a point to remove it.",
	&"heavies": "WS2: try it in Live with the loadout.",
	&"enemies": "Drag the rings: body radius, bite reach, sight. Spawn some in Live; changes reach them as you make them.",
	&"rigs": "Opens its scene in the editor; every change goes through it (Ctrl+Z works, Save saves the scene).",
	&"effects": "WS3: layers as timeline tracks and a looping preview.",
	&"statuses": "Plain fields for now: the inspector beside this.",
	&"relics": "Plain fields for now: the inspector beside this.",
	&"waves": "WS4: enemies get a \"Send to wave\".",
	&"things": "Plain fields for now: the inspector beside this.",
}

var path: String = ""
## The Workshop tab (workshop_view.gd): its inspector, Live and the bench settings.
var view: Control


func _ready() -> void:
	add_theme_constant_override(&"separation", 10)
	var kind: StringName = WorkshopLibrary.kind_of(path)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 10)
	add_child(head)
	var icon: TextureRect = TextureRect.new()
	icon.texture = ICONS.get_icon(String(kind), Color("#ffd447"), 28)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(icon)
	var title: Label = Label.new()
	title.text = WorkshopLibrary.label(path)
	title.add_theme_font_size_override(&"font_size", 22)
	head.add_child(title)
	var where: Label = Label.new()
	where.text = path
	where.modulate = DIM
	add_child(where)
	var row: HBoxContainer = HBoxContainer.new()
	add_child(row)
	if kind == &"rigs":
		_button(row, "Open scene", "open", func() -> void: EditorInterface.open_scene_from_path(path))
	_button(row, "Show in FileSystem", "search", func() -> void: EditorInterface.select_file(path))
	var note: Label = Label.new()
	note.text = COMING.get(kind, "")
	note.modulate = DIM
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)


func _button(parent: Control, text: String, icon: String, f: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.icon = ICONS.get_icon(icon)
	b.pressed.connect(f)
	parent.add_child(b)
	return b
