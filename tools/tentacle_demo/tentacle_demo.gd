@tool
extends Area
## A room full of live tentacles (areas/pieces/tentacle_arm.gd), after Smitner Studio's Tentacle Arm
## showcase (https://github.com/Smitner-Studio/tentacle-arm-showcase, MIT: the license is beside this
## file). Run with F6: fly about, get lunged at, shoot back. You can't die in here.
##
## T: what they follow (you, the mouse, nobody). E / Q: an eye more / fewer on the picked arm.
## V: the joints (the showcase's debug view). H: the panel. The panel's sliders change a copy of the
## picked arm's def while it runs; nothing is saved. To keep a number, set it in tools/tentacle_demo/.

enum Joints { OFF, JOINTS, DIRECTIONS, WAVE, LENGTHS, ALL }

const AFTER_NAMES: Array[String] = ["You", "Mouse", "Nobody"]
const LOOK_NAMES: Array[String] = ["Ink rings", "Flesh", "Printed", "Black"]
const JOINT_NAMES: Array[String] = ["Off", "Joints", "Directions", "Wave", "Link lengths", "All"]
## [label, TentacleDef field, min, max, step]
const SLIDERS: Array[Array] = [
	["Length", &"length", 100.0, 1000.0, 5.0],
	["Root radius", &"radius_root", 4.0, 100.0, 0.5],
	["Tip radius", &"radius_tip", 1.0, 40.0, 0.5],
	["Taper", &"taper", 0.2, 3.0, 0.05],
	["Uneven", &"vary", 0.0, 0.9, 0.01],
	["Swells", &"vary_count", 2.0, 30.0, 1.0],
	["Shade", &"shade_share", 0.0, 1.0, 0.01],
	["Max bend", &"max_bend", 4.0, 60.0, 1.0],
	["Momentum", &"momentum", 0.0, 0.95, 0.01],
	["Eagerness", &"eagerness", 1.0, 20.0, 0.1],
	["Wave size", &"wave_size", 0.0, 80.0, 0.5],
	["Waves", &"wave_count", 0.0, 5.0, 0.05],
	["Wave speed", &"wave_speed", 0.0, 12.0, 0.1],
	["Tip wiggle", &"tip_wiggle", 0.0, 90.0, 1.0],
	["Tip waves", &"tip_waves", 0.0, 5.0, 0.05],
	["Strike every", &"strike_every", 0.0, 8.0, 0.1],
]

var _arms: Array[TentacleArm] = []
var _saved: Array[TentacleDef] = []  ## each arm's def as it came (Reset)
var _pick: int = 0
var _after: int = 0
var _joints_mode: Joints = Joints.OFF
var _was_god: bool = false
var _panel: PanelContainer
var _arm_pick: OptionButton
var _after_pick: OptionButton
var _look_pick: OptionButton
var _joints_pick: OptionButton
var _eyes_label: Label
var _stats: Label
var _sliders: Dictionary = {}  ## field → [HSlider, value Label]
var _cost: float = 0.0


func _ready() -> void:
	super._ready()
	if Engine.is_editor_hint():
		return
	_was_god = Tune.god
	Tune.god = true
	for n: Node in $Arms.get_children():
		var a: TentacleArm = n as TentacleArm
		if a != null:
			_saved.append(a.def)
			a.def = a.def.duplicate()
			_arms.append(a)
	$Joints.draw.connect(_draw_joints)
	_build_panel()
	_show_arm(0)


func _exit_tree() -> void:
	if not Engine.is_editor_hint():
		Tune.god = _was_god
	super._exit_tree()


func _process(delta: float) -> void:
	super._process(delta)
	if Engine.is_editor_hint() or _stats == null:  # (Area runs it once before the panel's there)
		return
	if _joints_mode != Joints.OFF:
		$Joints.queue_redraw()
	var us: int = 0
	for a: TentacleArm in _arms:
		us += a.cost_usec
	_cost = lerpf(_cost, us / 1000.0, 0.05)
	_stats.text = "%d arms, %.1f ms a frame" % [_arms.size(), _cost]


## Clicks and held fire on the panel don't reach the guns.
func _input(event: InputEvent) -> void:
	if Engine.is_editor_hint() or _panel == null or not event is InputEventMouseButton:
		return
	if _panel.visible and _panel.get_global_rect().has_point((event as InputEventMouseButton).position):
		for action: StringName in [&"primary", &"special", &"beast", &"use"]:
			Input.action_release(action)


func _unhandled_key_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if Engine.is_editor_hint() or k == null or not k.pressed or k.echo:
		return
	match k.physical_keycode:
		KEY_T:
			_set_after((_after + 1) % AFTER_NAMES.size())
		KEY_E:
			_change_eyes(1)
		KEY_Q:
			_change_eyes(-1)
		KEY_V:
			_set_joints((_joints_mode + 1) % JOINT_NAMES.size())
		KEY_H:
			_panel.visible = not _panel.visible


func _set_after(to: int) -> void:
	_after = to
	_after_pick.select(to)
	for a: TentacleArm in _arms:
		a.after = to as TentacleArm.After


func _set_joints(to: int) -> void:
	_joints_mode = to as Joints
	_joints_pick.select(to)
	$Joints.queue_redraw()


func _change_eyes(by: int) -> void:
	var a: TentacleArm = _arms[_pick]
	if by > 0:
		a.add_eye()
	else:
		a.remove_eye()
	_eyes_label.text = "%d" % a.eye_count()


## Puts an arm's numbers on the panel.
func _show_arm(i: int) -> void:
	_pick = i
	var d: TentacleDef = _arms[i].def
	for field: StringName in _sliders:
		(_sliders[field][0] as HSlider).set_value_no_signal(d.get(field))
		_show_value(field)
	_look_pick.select(d.look)
	_eyes_label.text = "%d" % _arms[i].eye_count()


func _show_value(field: StringName) -> void:
	(_sliders[field][1] as Label).text = str(snappedf((_sliders[field][0] as HSlider).value, 0.01))


## Another look on the picked arm: its colours come from that look's preset, its shape stays.
func _set_look(to: int) -> void:
	var from: TentacleDef = load("res://tools/tentacle_demo/%s.tres" % ["ink", "flesh", "printed", "black"][to])
	var d: TentacleDef = _arms[_pick].def
	for field: StringName in [&"look", &"fill", &"shade", &"line", &"line_width", &"shade_share", &"dot", &"beads", &"hot"]:
		d.set(field, from.get(field))
	_show_arm(_pick)


func _reset() -> void:
	_arms[_pick].def = _saved[_pick].duplicate()
	_show_arm(_pick)


# ---------------- the panel ----------------

func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.position = Vector2(16, 144)  # (under the HUD)
	_panel.custom_minimum_size.x = 360
	$Overlay.add_child(_panel)
	var margin: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	_panel.add_child(margin)
	var box: VBoxContainer = VBoxContainer.new()
	margin.add_child(box)
	_after_pick = _picker(box, "Follow (T)", AFTER_NAMES, _set_after)
	_joints_pick = _picker(box, "Joints (V)", JOINT_NAMES, _set_joints)
	box.add_child(HSeparator.new())
	var names: Array[String] = []
	for a: TentacleArm in _arms:
		names.append(String(a.name))
	_arm_pick = _picker(box, "Arm", names, _show_arm)
	_look_pick = _picker(box, "Look", LOOK_NAMES, _set_look)
	var eyes_row: HBoxContainer = _row(box, "Eyes (Q / E)")
	_button(eyes_row, "−", _change_eyes.bind(-1))
	_eyes_label = Label.new()
	_eyes_label.custom_minimum_size.x = 36
	_eyes_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	eyes_row.add_child(_eyes_label)
	_button(eyes_row, "+", _change_eyes.bind(1))
	for s: Array in SLIDERS:
		_slider(box, s)
	_button(box, "Reset arm", _reset)
	_stats = Label.new()
	_stats.modulate = Color(1, 1, 1, 0.6)
	box.add_child(_stats)
	var hint: Label = Label.new()
	hint.text = "H hides this"
	hint.modulate = Color(1, 1, 1, 0.6)
	box.add_child(hint)


func _row(box: Container, text: String) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = text
	l.custom_minimum_size.x = 120
	row.add_child(l)
	box.add_child(row)
	return row


func _picker(box: Container, text: String, items: Array[String], on_pick: Callable) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for i: String in items:
		o.add_item(i)
	o.focus_mode = Control.FOCUS_NONE  # (Space and the arrows stay the game's)
	o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o.item_selected.connect(on_pick)
	_row(box, text).add_child(o)
	return o


func _button(box: Container, text: String, on_press: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size.x = 36
	b.pressed.connect(on_press)
	box.add_child(b)


func _slider(box: Container, s: Array) -> void:
	var field: StringName = s[1]
	var row: HBoxContainer = _row(box, s[0])
	var h: HSlider = HSlider.new()
	h.min_value = s[2]
	h.max_value = s[3]
	h.step = s[4]
	h.focus_mode = Control.FOCUS_NONE
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(h)
	var v: Label = Label.new()
	v.custom_minimum_size.x = 48
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(v)
	_sliders[field] = [h, v]
	h.value_changed.connect(func(to: float) -> void:
		_arms[_pick].def.set(field, to)
		_show_value(field))


# ---------------- the joints ----------------

func _draw_joints() -> void:
	if _joints_mode == Joints.OFF:
		return
	var on: Node2D = $Joints
	var all: bool = _joints_mode == Joints.ALL
	for a: TentacleArm in _arms:
		var j: PackedVector2Array = a.joints_global()
		if j.size() < 2 or a.mood == TentacleArm.Mood.GONE:
			continue
		var link: float = a.def.length / a.def.joints
		for i: int in range(1, j.size()):
			var d: Vector2 = (j[i] - j[i - 1]).normalized()
			if all or _joints_mode == Joints.LENGTHS:  # green: as long as it should be; red: stretched
				var off: float = absf(j[i].distance_to(j[i - 1]) - link) / link
				on.draw_line(j[i - 1], j[i], Color.GREEN.lerp(Color.RED, clampf(off / 0.1, 0.0, 1.0)), 3.0)
			if all or _joints_mode == Joints.DIRECTIONS:
				on.draw_line(j[i], j[i] + d * 18.0, Color.YELLOW, 2.0)
			if all or _joints_mode == Joints.WAVE:
				var w: Vector2 = d.orthogonal() * a.def.wave_size * sin(PI * i / (j.size() - 1))
				on.draw_line(j[i] - w, j[i] + w, Color.CYAN, 2.0)
		for p: Vector2 in j:
			on.draw_circle(p, 4.0, Color("#ff2a4a"))
