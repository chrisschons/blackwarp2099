class_name DungeonEnd
extends CanvasLayer
## The screen after beating a dungeon's guardian and flying out (DungeonRun adds it): how the run is
## going, then on to the next dungeon, back for a reward you left, or home. Pauses meanwhile.

var _box: VBoxContainer
var _line: Label
var _title: Label
var _first: Button
var _stay: Button


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.02, 0.05, 0.85)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	center.add_child(_box)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 28)
	_box.add_child(_title)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_line)
	_first = _button("Next dungeon", func() -> void: DungeonRun.next())
	_stay = _button("Go back for your reward", func() -> void: pass)
	_button("Leave, keeping what you carry", func() -> void: DungeonRun.give_up())


func _button(text: String, then: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		then.call())
	_box.add_child(b)
	return b


func show_for(number: int, seconds: float, kills: int, reward_left: bool) -> void:
	_title.text = "Dungeon %d cleared" % number
	_first.text = "On to dungeon %d" % (number + 1)
	_line.text = "%d:%02d   %d kills%s" % [int(seconds) / 60, int(seconds) % 60, kills,
		"\nYou haven't taken a reward." if reward_left else ""]
	_stay.visible = reward_left
	visible = true
	get_tree().paused = true
	(_stay if reward_left else _first).grab_focus()
