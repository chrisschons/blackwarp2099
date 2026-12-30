class_name Tutorial
extends Node2D
## Runs the tutorial (areas/tutorial/tutorial.tscn, opened from the title screen). Its children: the
## TutorialSteps, in order, and `Exit`, where the way out opens after the last. Shows what to do along
## the bottom of the screen, in the keys or pad buttons in use.
## It isn't one of the world's areas and isn't a dungeon run, so your place in the world and a saved
## run stay as they were. Dying starts again at the last step with an Entrance, with what you had there.

const SCENE: String = "res://areas/tutorial/tutorial.tscn"
const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const DIM: Color = Color("#b3abc4")
const KEY: String = "#ffd447"
## "Done" shows this long before the next lesson.
const DONE_FOR: float = 0.9
const EXIT_REACH: float = 110.0

## Where dying starts again, and the loadout then (empty: the start).
static var _from: int = 0
static var _kit: Dictionary = {}

var steps: Array[TutorialStep] = []
var at: int = 0
var _done_for: float = 0.0
var _exit: Tear
var _over: bool = false
var _shown: String = ""
var _count: Label
var _title: Label
var _text: RichTextLabel


## From the title screen: from the start, with a new run's loadout.
static func begin() -> void:
	_from = 0
	_kit = {}
	Areas.go_scene(load(SCENE) as PackedScene)


func _ready() -> void:
	for n: Node in get_children():
		if n is TutorialStep:
			steps.append(n)
	at = clampi(_from, 0, steps.size() - 1)
	if _kit.is_empty():
		var primaries: Array[WeaponDef] = []
		var specials: Array[WeaponDef] = []
		for w: WeaponDef in DungeonDef.main().start_weapons:
			(primaries if w.slot == WeaponDef.Slot.PRIMARY else specials).append(w)
		Run.begin(primaries, specials)
	else:
		Run.from_save(_kit)
	for i: int in at:
		if steps[i].gate != null:
			steps[i].gate.free_way(true)
	var e: Entrance = steps[at].entrance()
	if e != null:  # (before the Area places the player: children are ready first)
		Area.current(self).default_entrance = e.id
	_build_panel()
	steps[at].prepare.call_deferred()  # (the area is still starting its children)
	_solid_gates.call_deferred()


## The closed gates stop shots too.
func _solid_gates() -> void:
	var shapes: Array[PackedVector2Array] = []
	for s: TutorialStep in steps:
		if s.gate != null and s.gate.blocked():
			shapes.append(s.gate.shape())
	Area.current(self).solids.set_live(shapes)


func _physics_process(delta: float) -> void:
	var p: Player = Combat.current.player if Combat.current != null else null
	if p == null or p.dead or _over:
		return
	if _done_for > 0.0:
		_done_for -= delta
	elif at >= steps.size():
		if _exit.open_amount > 0.8 and p.global_position.distance_to(_exit.global_position) < EXIT_REACH:
			_finish()
	elif not steps[at].started:
		if p.global_position.x >= steps[at].global_position.x:
			_start(steps[at])
	elif steps[at].met():
		_complete(p)
	_show()


func _start(step: TutorialStep) -> void:
	if step.entrance() != null:
		_from = at
		_kit = Run.to_save()
	step.start()


## On to the next lesson, with full health.
func _complete(p: Player) -> void:
	Sfx.play(&"ui_select")
	p.hp = p.max_hp
	_done_for = DONE_FOR
	if steps[at].gate != null:
		steps[at].gate.free_way()
		_solid_gates()
	at += 1
	if at < steps.size():
		steps[at].prepare()
	else:
		_open_exit()


func _open_exit() -> void:
	_exit = Tear.new()
	_exit.size = Vector2(460, 460)
	_exit.start_open = false
	_exit.debug_key = KEY_NONE
	_exit.position = ($Exit as Node2D).position
	add_child(_exit)
	_exit.open()


# ---------------- what to do, along the bottom ----------------

func _build_panel() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 4  # with the HUD
	add_child(layer)
	var panel: PanelContainer = PanelContainer.new()
	var bg: StyleBoxFlat = StyleBoxFlat.new()
	bg.bg_color = Color(INK, 0.88)
	bg.border_color = CREAM
	bg.border_width_left = 4
	bg.set_content_margin_all(20)
	bg.content_margin_left = 28
	panel.add_theme_stylebox_override(&"panel", bg)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.custom_minimum_size.x = 820
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_bottom = -36
	layer.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	_count = _label(box, 16, DIM)
	_title = _label(box, 32, CREAM)
	_text = RichTextLabel.new()
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text.add_theme_font_size_override(&"normal_font_size", 23)
	_text.add_theme_color_override(&"default_color", CREAM)
	box.add_child(_text)


func _label(box: VBoxContainer, size: int, color: Color) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override(&"font_size", size)
	l.add_theme_color_override(&"font_color", color)
	box.add_child(l)
	return l


static func _gold(text: String) -> String:
	return "[color=%s]%s[/color]" % [KEY, text]


## A lesson's text with what to press filled in, picked out in gold. "{turn}" says how to face the other way.
static func worded(text: String, pad: bool) -> String:
	var names: Dictionary = InputNames.all(pad)
	for k: String in names:
		names[k] = _gold(names[k])
	names["turn"] = "%s turns you round" % names["flip"]
	if pad and TriggerFacing.on:
		names["turn"] = "%s faces left, %s faces right" % [_gold(InputNames.short(&"face_left", true)), _gold(InputNames.short(&"face_right", true))]
	return text.format(names)


func _show() -> void:
	var title: String = ""
	var text: String = ""
	if _done_for > 0.0:
		title = "Done"
	elif at >= steps.size():
		title = "That's everything"
		text = "Fly into the tear to finish."
	elif not steps[at].started:
		title = "The way is open"
		text = "Fly on to the right."
	else:
		var p: Vector2i = steps[at].progress()
		title = steps[at].title + ("   %d / %d" % [p.x, p.y] if p.y > 1 else "")
		text = steps[at].text
	var all: String = "%s|%s|%d|%s|%s" % [title, text, at, InputNames.pad, TriggerFacing.on]
	if all == _shown:
		return
	_shown = all
	_count.text = "TUTORIAL  %d / %d   ·   %s to pause or leave" % [mini(at + 1, steps.size()), steps.size(), InputNames.short(&"pause")]
	_title.text = title
	_text.text = worded(text, InputNames.pad)


# ---------------- the end ----------------

## Straight into a dungeon run, unless one is saved (a new one would replace it: the title screen has
## Continue, and asks first).
func _finish() -> void:
	_over = true
	get_tree().paused = true
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = 5
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.02, 0.05, 0.85)
	layer.add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var box: VBoxContainer = VBoxContainer.new()
	center.add_child(box)
	var head: Label = _label(box, 28, CREAM)
	head.text = "Tutorial done"
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var first: Button
	if DungeonRun.saved() == 0:
		first = _button(box, "Start a dungeon run", DungeonRun.begin)
	var home: Button = _button(box, "Title screen", func() -> void: get_tree().change_scene_to_file(TitleScreen.SCENE))
	(first if first != null else home).grab_focus()


func _button(box: VBoxContainer, text: String, then: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(func() -> void:
		Sfx.play(&"ui_select")
		get_tree().paused = false
		then.call())
	box.add_child(b)
	return b
