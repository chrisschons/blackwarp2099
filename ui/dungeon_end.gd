class_name DungeonEnd
extends CanvasLayer
## The screen after beating a dungeon's guardian and flying out (DungeonRun adds it): how the run
## went, then another one, the same one again, or out. Pauses meanwhile.

var _box: VBoxContainer
var _line: Label
var _first: Button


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
	var title: Label = Label.new()
	title.text = "You made it out."
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	_box.add_child(title)
	_line = Label.new()
	_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_box.add_child(_line)
	_first = _button("New dungeon", func() -> void: DungeonRun.start(DungeonLayout.make(DungeonRun.def, randi() % 1000000)))
	_button("Same one again", func() -> void: DungeonRun.retry())
	_button("Leave", func() -> void: DungeonRun.give_up())


func _button(text: String, then: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		visible = false
		get_tree().paused = false
		then.call())
	_box.add_child(b)
	return b


func show_for(seconds: float, found: int, rooms: int, kills: int, seed_value: int) -> void:
	_line.text = "%d:%02d   %d of %d rooms   %d kills   seed %d" % [int(seconds) / 60, int(seconds) % 60, found, rooms, kills, seed_value]
	visible = true
	get_tree().paused = true
	_first.grab_focus()
