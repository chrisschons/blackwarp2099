class_name TitleScreen
extends Control
## The title screen (`ui/title_screen.tscn`, opened by `game/boot.tscn`): Continue when a dungeon run
## is saved, Explore (the world, where you left off), Dungeon Run (a new run from dungeon 1) and Tutorial.
## Getting here puts a run aside, as quitting does: it stays saved at the start of its dungeon.
## Mouse, keys (arrows or W / S, Enter) or a pad (stick or d-pad, A).

const SCENE: String = "res://ui/title_screen.tscn"
const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const DIM: Color = Color("#b3abc4")
const OPTION_FONT: int = 40
const NOTE_FONT: int = 20

## The music here (none: the game's own).
@export var music: MusicDef

@onready var _menu: VBoxContainer = %Menu

var _continue: Button
var _explore: Button
var _dungeon: Button
var _tutorial: Button
var _notes: Dictionary[Button, Label] = {}
## Dungeon Run was pressed once with a run saved: the next press starts over.
var _armed: bool = false
## The option to come back to when nothing has focus (after F8's list closes).
var _last: Button


func _ready() -> void:
	DungeonRun.set_aside()
	Run.end()
	Sfx.music(music)
	_continue = _option("Continue", _on_continue)
	_explore = _option("Explore", _on_explore)
	_dungeon = _option("Dungeon Run", _on_dungeon)
	_dungeon.focus_exited.connect(_disarm)
	_tutorial = _option("Tutorial", Tutorial.begin)
	_notes[_tutorial].text = "Learn to fly, and your Fast, Heavy and Beast attacks"
	_refresh()


## What the save offers: Continue only with a run saved, and it's picked first then.
func _refresh() -> void:
	var saved: int = DungeonRun.saved()
	_continue.get_parent().visible = saved > 0
	_notes[_continue].text = "Dungeon %d, from its entrance" % saved
	_notes[_explore].text = "Roam the world" if Progress.room == "" else "Roam the world from where you left it"
	_disarm()
	_last = _continue if saved > 0 else _explore
	_last.grab_focus()


func _process(_delta: float) -> void:
	if get_viewport().gui_get_focus_owner() == null:
		_last.grab_focus()


## W and S move too (the arrows, stick and d-pad already do).
func _unhandled_key_input(event: InputEvent) -> void:
	var by: int = int(event.is_action_pressed("move_down")) - int(event.is_action_pressed("move_up"))
	var from: Control = get_viewport().gui_get_focus_owner()
	if by == 0 or from == null:
		return
	(from.find_next_valid_focus() if by > 0 else from.find_prev_valid_focus()).grab_focus()
	get_viewport().set_input_as_handled()


# ---------------- the options ----------------

func _on_continue() -> void:
	if DungeonRun.resume():
		Areas.go_scene(DungeonRun.scene())
	else:  # (its weapons are gone from the game)
		Progress.dungeon = {}
		_refresh()


func _on_explore() -> void:
	Areas.start()


## With a run saved it asks once (the button says so), since a new run takes its place.
func _on_dungeon() -> void:
	if DungeonRun.saved() > 0 and not _armed:
		_armed = true
		_dungeon.text = "Start over?"
		_notes[_dungeon].text = "Your run in dungeon %d will be lost" % DungeonRun.saved()
		return
	DungeonRun.begin()


func _disarm() -> void:
	_armed = false
	_dungeon.text = "Dungeon Run"
	_notes[_dungeon].text = "Start at dungeon 1 and see how far you get"


# ---------------- building it ----------------

## A big text button with a line under it.
func _option(text: String, then: Callable) -> Button:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 0)
	_menu.add_child(box)
	var b: Button = Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override(&"font_size", OPTION_FONT)
	b.add_theme_color_override(&"font_color", Color(CREAM, 0.75))
	for c: StringName in [&"font_focus_color", &"font_hover_color", &"font_pressed_color", &"font_hover_pressed_color"]:
		b.add_theme_color_override(c, CREAM)
	for s: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		b.add_theme_stylebox_override(s, _bar(Color.TRANSPARENT))
	b.add_theme_stylebox_override(&"focus", _bar(CREAM))
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(func() -> void: _last = b)
	b.pressed.connect(func() -> void: Sfx.play(&"ui_select"))
	b.pressed.connect(then)
	box.add_child(b)
	var note: Label = Label.new()
	note.add_theme_font_size_override(&"font_size", NOTE_FONT)
	note.add_theme_color_override(&"font_color", DIM)
	var inset: MarginContainer = MarginContainer.new()
	inset.add_theme_constant_override(&"margin_left", 24)
	inset.add_child(note)
	box.add_child(inset)
	_notes[b] = note
	return b


## A line down the left side: which option has focus.
static func _bar(color: Color) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = Color.TRANSPARENT
	s.border_color = color
	s.border_width_left = 4
	s.content_margin_left = 24
	s.content_margin_right = 24
	return s
