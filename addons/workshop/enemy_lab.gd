@tool
extends "res://addons/workshop/workspace.gd"
## The enemy workspace (WS4). Two views with draggable rings: **Body** (radius, and the bite's
## reach beyond it; the rig at rest if it has one) and **Sight** (the brain's sight, with the body
## and a player to scale). Each drag is one undo step. In Demo: spawn 1, 5 or 20 ahead of the player,
## brains on or off, the trace (paths, sight, state, tells), dummy rows off; every change here (a
## ring, or the inspector) is sent to Demo at once, saved or not, so the spawned ones change as you
## tune. "Use as the dummy row" times kills against the loadout on the bench; "Send to wave" adds it
## to a wave's mix.

const ACCENT: Color = Color("#ffd447")
const INK: Color = Color("#0b0a12")
const BODY: Color = Color("#d8d2e6")
const BITE: Color = Color("#ff3f7f")
const SIGHT: Color = Color("#35e0c0")
const PLAYER_R: float = 6.0  ## the player's collision radius, for scale
const PICK: float = 7.0

var _def: EnemyDef
var _body: Control
var _sight: Control
var _rig_box: SubViewportContainer
var _rig_cam: Camera2D
var _drag: Dictionary = {}  ## { canvas, key, before }
var _hover: String = ""
var _row_info: Label
var _waves: Array = []


func _ready() -> void:
	super()
	_def = load(path) as EnemyDef if ResourceLoader.exists(path) else null
	if _def == null or view == null:
		return
	_build_views()
	_build_demo()
	_build_wave()
	view.connect(&"edited", _send_tune)
	view.connect(&"stats", _on_stats)


func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")
	view.call(&"send_setup")


# ---------------- the two views ----------------

func _build_views() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	var stack: Control = Control.new()  # the rig under the body view's rings
	stack.custom_minimum_size = Vector2(260, 260)
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(stack)
	var back: ColorRect = ColorRect.new()
	back.color = INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(back)
	if _def.rig != null:
		_rig_box = SubViewportContainer.new()
		_rig_box.stretch = true
		_rig_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		_rig_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(_rig_box)
		var vp: SubViewport = SubViewport.new()
		vp.transparent_bg = true
		_rig_box.add_child(vp)
		_rig_cam = Camera2D.new()
		vp.add_child(_rig_cam)
		vp.add_child(_def.rig.instantiate())
	_body = _canvas(stack, "body")
	_body.set_anchors_preset(Control.PRESET_FULL_RECT)
	var s: Control = Control.new()
	s.custom_minimum_size = Vector2(260, 260)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(s)
	_sight = _canvas(s, "sight")
	_sight.set_anchors_preset(Control.PRESET_FULL_RECT)


func _canvas(parent: Control, which: String) -> Control:
	var c: Control = Control.new()
	c.set_meta(&"which", which)
	c.focus_mode = Control.FOCUS_CLICK
	c.draw.connect(_draw_view.bind(c))
	c.gui_input.connect(_input_view.bind(c))
	parent.add_child(c)
	return c


func _brain_sight() -> float:
	return _def.brain.sight if _def.brain != null else 0.0


## Pixels per world unit in a view: Body fits the bite ring, Sight fits the sight ring.
func _scale(c: Control) -> float:
	var half: float = minf(c.size.x, c.size.y) * 0.42
	if c.get_meta(&"which") == "body":
		return half / maxf(_def.radius + (_def.bite_reach if _def.bite else 0.0) + 2.0, 4.0)
	return half / maxf(_brain_sight(), _def.radius * 4.0)


## The rings in a view: key → { r (world units), color, owner, prop }.
func _rings(c: Control) -> Dictionary:
	var out: Dictionary = {}
	if c.get_meta(&"which") == "body":
		out["radius"] = { "r": _def.radius, "color": BODY, "owner": _def, "prop": &"radius", "base": 0.0 }
		if _def.bite:
			out["bite_reach"] = { "r": _def.radius + _def.bite_reach, "color": BITE, "owner": _def, "prop": &"bite_reach", "base": _def.radius }
	elif _def.brain != null:
		out["sight"] = { "r": _def.brain.sight, "color": SIGHT, "owner": _def.brain, "prop": &"sight", "base": 0.0 }
	return out


func _process(_delta: float) -> void:
	if _body == null or not is_visible_in_tree():
		return
	if _rig_cam != null:
		var z: float = _scale(_body)
		if z > 0.0:
			_rig_cam.zoom = Vector2(z, z)
	_body.queue_redraw()
	_sight.queue_redraw()


func _draw_view(c: Control) -> void:
	var mid: Vector2 = c.size / 2.0
	var k: float = _scale(c)
	var font: Font = get_theme_default_font()
	if _rig_box == null or c == _sight:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), INK)
	if c == _body and _rig_box == null:
		c.draw_circle(mid, _def.radius * k, Color(_def.color, 0.85))
	if c == _sight:
		c.draw_circle(mid, maxf(_def.radius * k, 2.0), _def.color)
		var pr: Vector2 = mid + Vector2(minf(_brain_sight() * 0.7, c.size.x * 0.4 / maxf(k, 0.0001)) * k, 0)
		c.draw_circle(pr, maxf(PLAYER_R * k, 2.0), Color.WHITE)
		c.draw_string(font, pr + Vector2(-14, -10), "player", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	var y: float = 16.0
	var rings: Dictionary = _rings(c)
	for key: String in rings:
		var ring: Dictionary = rings[key]
		var on: bool = key == _hover or (not _drag.is_empty() and _drag.key == key)
		c.draw_arc(mid, float(ring.r) * k, 0.0, TAU, 96, ring.color, 3.0 if on else 1.5, true)
		var val: float = float((ring.owner as Resource).get(ring.prop))
		c.draw_string(font, Vector2(8, y), "%s %.1f" % [key.replace("_", " "), val], HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			ring.color)
		y += 16.0
	if c == _sight and _def.brain == null:
		c.draw_string(font, Vector2(8, 16), "No brain: it doesn't look for you.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)


func _ring_at(c: Control, p: Vector2) -> String:
	var d: float = p.distance_to(c.size / 2.0)
	var k: float = _scale(c)
	var best: String = ""
	var bd: float = PICK
	var rings: Dictionary = _rings(c)
	for key: String in rings:
		var off: float = absf(d - float(rings[key].r) * k)
		if off < bd:
			bd = off
			best = key
	return best


func _input_view(e: InputEvent, c: Control) -> void:
	var mb: InputEventMouseButton = e as InputEventMouseButton
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var key: String = _ring_at(c, mb.position)
			if key != "":
				var ring: Dictionary = _rings(c)[key]
				_drag = { "canvas": c, "key": key, "owner": ring.owner, "prop": ring.prop,
					"before": (ring.owner as Resource).get(ring.prop), "base": ring.base, "k": _scale(c) }
		elif not _drag.is_empty():
			_commit()
		c.accept_event()
	elif mm != null:
		if not _drag.is_empty():
			var world: float = mm.position.distance_to(c.size / 2.0) / float(_drag.k)  # the scale holds still while dragging
			var v: float = maxf(0.0, snappedf(world - float(_drag.base), 0.5 if _drag.prop != &"sight" else 10.0))
			if _drag.prop == &"radius":
				v = maxf(1.0, v)
			(_drag.owner as Resource).set(_drag.prop, v)
			_send_tune()
		else:
			_hover = _ring_at(c, mm.position)
			c.mouse_default_cursor_shape = Control.CURSOR_HSIZE if _hover != "" else Control.CURSOR_ARROW


func _commit() -> void:
	var owner: Resource = _drag.owner
	var prop: StringName = _drag.prop
	var after: Variant = owner.get(prop)
	var before: Variant = _drag.before
	_drag = {}
	if after == before:
		return
	owner.set(prop, before)
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Enemy %s" % prop, UndoRedo.MERGE_DISABLE, _def)
	ur.add_do_property(owner, prop, after)
	ur.add_undo_property(owner, prop, before)
	ur.commit_action()
	view.call(&"mark_edited")


# ---------------- Demo ----------------

func _build_demo() -> void:
	var l: Label = Label.new()
	l.text = "In Demo"
	l.add_theme_color_override(&"font_color", ACCENT)
	add_child(l)
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override(&"separation", 8)
	add_child(r)
	for n: int in [1, 5, 20]:
		_button(r, "Spawn %d" % n, "enemies", _spawn.bind(n))
	_button(r, "Clear", "stop", func() -> void: view.call(&"send", "clear"))
	for t: Array in [["Brains", "brains", true], ["Trace", "trace", true], ["Dummy rows", "rows", true], ["Auto-fire", "auto", true]]:
		var c: CheckBox = CheckBox.new()
		c.text = t[0]
		c.button_pressed = _opt(t[1], t[2])
		var key: String = t[1]
		c.toggled.connect(func(on: bool) -> void: _put(key, on))
		r.add_child(c)
	var r2: HBoxContainer = HBoxContainer.new()
	add_child(r2)
	_button(r2, "Use as the dummy row", "weapons", func() -> void:
		(view.get(&"bench") as Dictionary)["rows"] = true
		_put("enemy", path), "Time kills of this enemy against the bench's weapon and loadout")
	_row_info = Label.new()
	_row_info.modulate = DIM
	r2.add_child(_row_info)


func _spawn(n: int) -> void:
	if not view.call(&"demo_on"):
		view.call(&"launch_demo")
		await get_tree().create_timer(2.0).timeout  # Demo says hello, gets its setup
		if not is_inside_tree():
			return
	_send_tune()
	view.call(&"send", "spawn", [{ "path": path, "n": n }])


## The def's and its brain's plain values (saved or not) to Demo.
func _send_tune() -> void:
	if _def == null:
		return
	view.call(&"send", "tune", [{ "path": path, "def": _plain(_def), "brain": _plain(_def.brain) if _def.brain != null else {} }])


static func _plain(r: Resource) -> Dictionary:
	var out: Dictionary = {}
	for p: Dictionary in r.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE == 0 or p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		if p.type in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_COLOR, TYPE_VECTOR2, TYPE_STRING]:
			out[p.name] = r.get(p.name)
	return out


func _on_stats(d: Dictionary) -> void:
	if str(_opt("enemy", "")) != path or not _opt("rows", true):
		_row_info.text = ""
		return
	var a: Dictionary = d.get("bench", {})
	if a.is_empty():
		return
	_row_info.text = "Row of these: time to kill %.2f s (avg), DPS %.1f, %d rows" % [float(a.get("ttk_avg", 0.0)),
		float(a.get("dps_all", 0.0)), int(a.get("rounds", 0))]


# ---------------- send to wave ----------------

func _build_wave() -> void:
	_waves = WorkshopLibrary.files_in("res://content/waves", "tres")
	if _waves.is_empty():
		return
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override(&"separation", 8)
	add_child(r)
	var pick: OptionButton = OptionButton.new()
	for w: String in _waves:
		pick.add_item(WorkshopLibrary.label(w))
	r.add_child(pick)
	_button(r, "Send to wave", "waves", func() -> void: _send_to_wave(_waves[pick.selected]),
		"Add it to the wave's mix (weight 1) and open the wave")


func _send_to_wave(wave_path: String) -> void:
	var wave: WaveDef = load(wave_path) as WaveDef
	if wave == null:
		return
	var before: Array[WaveEntry] = wave.mix.duplicate()
	var after: Array[WaveEntry] = wave.mix.duplicate()
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = _def
	after.append(entry)
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Send %s to %s" % [path.get_file(), wave_path.get_file()], UndoRedo.MERGE_DISABLE, wave)
	ur.add_do_property(wave, &"mix", after)
	ur.add_undo_property(wave, &"mix", before)
	ur.commit_action()
	view.call(&"_open", wave_path, true)
	view.call(&"mark_edited")
