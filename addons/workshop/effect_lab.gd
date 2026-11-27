@tool
extends "res://addons/workshop/workspace.gd"
## The effect workspace (WS3). A looping preview (fx_preview.gd, in its own SubViewport) over a
## backdrop; the caller's settings as sliders (power, count, direction, colour, radius, a moving
## host) with presets for a hit, a muzzle and a blast; the layers as timeline tracks. Drag a bar to
## retime the layer, drag its right end to change a running layer's duration, click it to edit
## that layer in the inspector. Edits show in the preview at once (it plays the loaded effect);
## Save writes the .tres. Send to Demo (in the toolbar) plays the saved file in Demo, at the row.

const FX_PREVIEW: Script = preload("res://addons/workshop/fx_preview.gd")
const ACCENT: Color = Color("#ffd447")
const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const ROW: float = 24.0
const LABEL_W: float = 150.0
const EDGE: float = 6.0
const GAME_VIEW: float = 540.0  ## world units the game shows top to bottom
## The preview's plain backgrounds (Colour: the picker beside it).
const BACKS: Array[String] = ["Black", "Gray", "White", "Colour"]
const BACK_COLORS: Dictionary = { "Black": Color("#0b0a12"), "Gray": Color("#6e6a72"), "White": Color("#f4f1ea") }
const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 8.0
## Sprites the preview's host can wear.
const WEARERS: Array[String] = ["res://img/sprites/pon.png", "res://img/npc/npc-wanda.png",
	"res://img/npc/npc-merchant.png", "res://img/sprites/drill-bulb.png", "res://img/sprites/test-bossman/body.png"]

var _def: EffectDef
var _viewport: SubViewport
var _world: Node2D
var _backdrop: Node
var _camera: Camera2D
var _fx: Node2D
var _timeline: Control
var _info: Label
var _sliders: Dictionary = {}  ## setting → Range
var _back_color: ColorPickerButton
var _zoom_label: Label
var _own_color: CheckBox
var _color: ColorPickerButton
var _drag: Dictionary = {}  ## { i, mode ("move" / "end"), x0, before, moved }
var _selected: int = -1


func _ready() -> void:
	super()
	_def = load(path) as EffectDef if ResourceLoader.exists(path) else null
	if _def == null or view == null:
		return
	_build_preview()
	_build_settings()
	_build_timeline()
	var note: Label = Label.new()
	note.text = "Effects must work on the Compatibility renderer: check a web export after adding a shader layer."
	note.modulate = DIM
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(note)
	visibility_changed.connect(_on_visibility)
	_apply()


func _opt(key: String, default: Variant) -> Variant:
	return ((view.get(&"bench") as Dictionary).get("fx", {}) as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	var b: Dictionary = view.get(&"bench")
	var fx: Dictionary = b.get("fx", {})
	fx[key] = value
	b["fx"] = fx
	view.call(&"save_bench")
	_apply()


# ---------------- the preview ----------------

func _build_preview() -> void:
	var bar: HBoxContainer = HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 8)
	add_child(bar)
	var o: OptionButton = OptionButton.new()
	o.tooltip_text = "The background behind the effect"
	for b: String in BACKS:
		o.add_item(b)
	o.select(BACKS.find(_backdrop_name()))
	o.item_selected.connect(func(i: int) -> void:
		_put("backdrop", BACKS[i])
		_set_backdrop())
	bar.add_child(o)
	_back_color = ColorPickerButton.new()
	_back_color.custom_minimum_size = Vector2(36, 0)
	_back_color.tooltip_text = "The Colour background"
	_back_color.color = Color(str(_opt("backdrop_color", "#2a3a4a")))
	_back_color.color_changed.connect(func(c: Color) -> void:
		_put("backdrop_color", c.to_html())
		_set_backdrop())
	bar.add_child(_back_color)
	_button(bar, "Fit", "reload", func() -> void: _set_zoom(1.0), "Back to the game's scale (scroll in the preview to zoom)")
	_zoom_label = Label.new()
	_zoom_label.modulate = DIM
	bar.add_child(_zoom_label)
	var pause: CheckBox = CheckBox.new()
	pause.text = "Pause"
	pause.toggled.connect(func(on: bool) -> void: _fx.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT)
	bar.add_child(pause)
	var ground: CheckBox = CheckBox.new()
	ground.text = "Ground"
	ground.tooltip_text = "A floor under the effect: particles with collide on bounce off it"
	ground.button_pressed = _opt("ground", false)
	ground.toggled.connect(func(on: bool) -> void:
		_put("ground", on)
		_fx.set(&"ground", on))
	bar.add_child(ground)
	var wear: OptionButton = OptionButton.new()
	wear.tooltip_text = "A sprite the host wears (effects emitting from the host's outline use it). Drag in the preview to move the host."
	wear.add_item("No wearer")
	for w: String in WEARERS:
		wear.add_item(w.get_file().get_basename())
	wear.select(maxi(0, WEARERS.find(str(_opt("wearer", ""))) + 1))
	wear.item_selected.connect(func(i: int) -> void:
		_put("wearer", WEARERS[i - 1] if i > 0 else "")
		_set_wearer())
	bar.add_child(wear)
	_button(bar, "Restart", "reload", func() -> void: _fx.call(&"restart"))
	_button(bar, "Effect", "effects", func() -> void:
		_selected = -1
		view.call(&"inspect", _def, path.get_file()), "Show the whole effect in the inspector")
	var box: SubViewportContainer = SubViewportContainer.new()
	box.stretch = true
	box.gui_input.connect(_on_preview_input)
	box.custom_minimum_size = Vector2(320, 360)
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(box)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 300)
	box.add_child(_viewport)
	_world = Node2D.new()
	_viewport.add_child(_world)
	_camera = Camera2D.new()
	_viewport.add_child(_camera)
	_camera.make_current()
	_fx = FX_PREVIEW.new()
	_viewport.add_child(_fx)
	_fx.set(&"ground", _opt("ground", false))
	_set_wearer()
	_set_backdrop()


func _set_wearer() -> void:
	var p: String = str(_opt("wearer", ""))
	_fx.set(&"wearer", load(p) as Texture2D if p != "" and ResourceLoader.exists(p) else null)
	_fx.call(&"restart")


## Holding the left button in the preview drags the host (to judge the trailing by hand); the
## wheel zooms.
func _on_preview_input(event: InputEvent) -> void:
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null and mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		_set_zoom(_zoom() * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15))
		return
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			_fx.set(&"drag_to", _to_world(mb.position))
			var d: EffectDef = _fx.get(&"def")
			if d != null and not d.loop:
				_fx.call(&"restart")
		else:
			_fx.set(&"drag_to", null)
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null and _fx.get(&"drag_to") != null:
		_fx.set(&"drag_to", _to_world(mm.position))


func _to_world(at: Vector2) -> Vector2:
	return _viewport.get_canvas_transform().affine_inverse() * at


## The saved background ("Ink" / "Cream" and area names from before: Black / White / Black).
func _backdrop_name() -> String:
	var n: String = str(_opt("backdrop", "Black"))
	if n == "Cream":
		return "White"
	return n if BACKS.has(n) else "Black"


func _set_backdrop() -> void:
	if _backdrop != null:
		_backdrop.queue_free()
		_backdrop = null
	var n: String = _backdrop_name()
	var r: ColorRect = ColorRect.new()
	r.color = BACK_COLORS[n] if BACK_COLORS.has(n) else Color(str(_opt("backdrop_color", "#2a3a4a")))
	r.position = Vector2(-4000, -4000)
	r.size = Vector2(8000, 8000)
	_backdrop = r
	_world.add_child(_backdrop)
	if _back_color != null:
		_back_color.visible = n == "Colour"
	_camera.position = Vector2.ZERO
	_fx.set(&"center", Vector2.ZERO)
	_fx.call(&"restart")


## The preview's zoom over the game's scale (1: as big as in the game).
func _zoom() -> float:
	return clampf(float(_opt("zoom", 1.0)), ZOOM_MIN, ZOOM_MAX)


func _set_zoom(z: float) -> void:
	var b: Dictionary = view.get(&"bench")
	var fx: Dictionary = b.get("fx", {})
	fx["zoom"] = clampf(z, ZOOM_MIN, ZOOM_MAX)
	b["fx"] = fx
	view.call(&"save_bench")  # (no _apply: the effect keeps playing)


func _process(_delta: float) -> void:
	if _fx == null or not is_visible_in_tree():
		return
	var vh: float = maxf(1.0, _viewport.size.y)
	var z: float = vh / GAME_VIEW * _zoom() * (1.0 + float(_fx.get(&"punch")))
	_zoom_label.text = "%d%%" % roundi(_zoom() * 100.0)
	_camera.zoom = Vector2(z, z)
	_timeline.queue_redraw()


func _on_visibility() -> void:
	var on: bool = is_visible_in_tree()
	_fx.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if on else SubViewport.UPDATE_DISABLED


# ---------------- the caller's settings ----------------

func _build_settings() -> void:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override(&"h_separation", 10)
	add_child(grid)
	_slider(grid, "Power", "power", 1.0, 0.0, 3.0, 0.05)
	_slider(grid, "Count (−1: its own)", "count", -1.0, -1.0, 300.0, 1.0)
	_slider(grid, "Direction °", "dir", 0.0, -180.0, 180.0, 5.0)
	_slider(grid, "Radius (−1: its own)", "radius", -1.0, -1.0, 400.0, 1.0)
	_slider(grid, "Host speed", "host_speed", 400.0, 0.0, 1200.0, 10.0)
	_slider(grid, "Loop every s", "period", 0.0, 0.0, 6.0, 0.1)
	_slider(grid, "Wind °", "wind_dir", 0.0, -180.0, 180.0, 5.0)
	_slider(grid, "Wind px/s", "wind", 0.0, 0.0, 600.0, 5.0)
	_slider(grid, "Gusts", "gusts", 0.0, 0.0, 1.0, 0.05)
	var r: HBoxContainer = HBoxContainer.new()
	add_child(r)
	var moving: CheckBox = CheckBox.new()
	moving.text = "Moving host"
	moving.button_pressed = _opt("moving", false)
	moving.toggled.connect(func(on: bool) -> void: _put("moving", on))
	r.add_child(moving)
	_own_color = CheckBox.new()
	_own_color.text = "Caller's colour"
	_own_color.button_pressed = _opt("use_color", false)
	_own_color.toggled.connect(func(on: bool) -> void: _put("use_color", on))
	r.add_child(_own_color)
	_color = ColorPickerButton.new()
	_color.custom_minimum_size = Vector2(48, 0)
	_color.color = Color(str(_opt("color", "#ff5a3d")))
	_color.color_changed.connect(func(c: Color) -> void: _put("color", c.to_html()))
	r.add_child(_color)
	_label_to(r, "  As:")
	_button(r, "Hit", "enemies", func() -> void: _preset({ "power": 1.0, "count": -1.0, "dir": 180.0, "radius": -1.0, "moving": false }))
	_button(r, "Muzzle", "weapons", func() -> void: _preset({ "power": 0.6, "count": -1.0, "dir": 0.0, "radius": -1.0, "moving": false }))
	_button(r, "Blast", "heavies", func() -> void: _preset({ "power": 1.5, "count": -1.0, "dir": 0.0, "radius": 80.0, "moving": false }))


func _label_to(parent: Control, text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	parent.add_child(l)


func _slider(grid: GridContainer, text: String, key: String, default: float, lo: float, hi: float, step: float) -> void:
	_label_to(grid, text)
	var s: SpinBox = SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(_opt(key, default))
	s.custom_minimum_size.x = 90
	s.value_changed.connect(func(v: float) -> void: _put(key, v))
	grid.add_child(s)
	_sliders[key] = s


func _preset(p: Dictionary) -> void:
	var b: Dictionary = view.get(&"bench")
	var fx: Dictionary = b.get("fx", {})
	fx.merge(p, true)
	b["fx"] = fx
	for k: String in p:
		if _sliders.has(k):
			(_sliders[k] as Range).set_value_no_signal(float(p[k]))
	view.call(&"save_bench")
	_apply()


## The caller's settings as Fx.play's args.
func _args() -> Dictionary:
	var a: Dictionary = { "power": float(_opt("power", 1.0)), "dir": Vector2.from_angle(deg_to_rad(float(_opt("dir", 0.0)))) }
	if float(_opt("count", -1.0)) >= 0.0:
		a["count"] = int(_opt("count", -1.0))
	if float(_opt("radius", -1.0)) >= 0.0:
		a["radius"] = float(_opt("radius", -1.0))
	if _opt("use_color", false):
		a["color"] = Color(str(_opt("color", "#ff5a3d")))
	return a


func _apply() -> void:
	_fx.set(&"def", _def)
	_fx.set(&"args", _args())
	_fx.set(&"moving", _opt("moving", false))
	_fx.set(&"host_speed", float(_opt("host_speed", 400.0)))
	_fx.call(&"set_wind", float(_opt("wind_dir", 0.0)), float(_opt("wind", 0.0)), float(_opt("gusts", 0.0)))
	var every: float = float(_opt("period", 0.0))
	_fx.set(&"period", every if every > 0.0 else EffectTimeline.length(_def) + 0.4)
	_fx.call(&"restart")


func fill_toolbar(bar: HBoxContainer) -> void:
	if _def != null:
		_button(bar, "Send to Demo", "effects", _send_to_demo, "Play the saved file in Demo, at the row")
	super(bar)


func _send_to_demo() -> void:
	if view.call(&"is_dirty", path):
		view.call(&"say", "Save the effect first: Demo plays the saved file.")
	if not view.call(&"send", "effect", [{ "path": path, "args": _args() }]):
		view.call(&"say", "Demo isn't running: the Demo button first.")


# ---------------- the timeline ----------------

func _build_timeline() -> void:
	_timeline = Control.new()
	_timeline.custom_minimum_size = Vector2(320, ROW * maxi(1, _def.layers.size()) + 22)
	_timeline.focus_mode = Control.FOCUS_CLICK
	_timeline.draw.connect(_draw_timeline)
	_timeline.gui_input.connect(_input_timeline)
	_timeline.mouse_default_cursor_shape = Control.CURSOR_ARROW
	add_child(_timeline)
	_info = Label.new()
	_info.modulate = DIM
	_info.text = "Drag a bar to retime it; drag a running layer's right end to change its duration; click to edit it."
	add_child(_info)


func _span() -> float:
	return maxf(EffectTimeline.length(_def), maxf(float(_fx.get(&"period")), 0.5))


func _px() -> float:  # pixels per second
	return (_timeline.size.x - LABEL_W - 8.0) / _span()


func _x(t: float) -> float:
	return LABEL_W + t * _px()


func _draw_timeline() -> void:
	var c: Control = _timeline
	var font: Font = get_theme_default_font()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("#15131c"))
	var span: float = _span()
	var step: float = 0.1 if span <= 2.0 else 0.5
	var t: float = 0.0
	while t <= span + 0.0001:  # the time ruler
		var x: float = _x(t)
		c.draw_line(Vector2(x, 0), Vector2(x, c.size.y), Color(1, 1, 1, 0.05 if fmod(t + 0.0001, step * 5.0) > step else 0.12))
		if fmod(t + 0.0001, step * 5.0) < step * 0.5:
			c.draw_string(font, Vector2(x + 2, 12), "%.1fs" % t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
		t += step
	for i: int in _def.layers.size():
		var L: EffectLayer = _def.layers[i]
		var y: float = 18.0 + i * ROW
		var col: Color = EffectTimeline.KIND_COLORS[L.kind]
		if i == _selected:
			c.draw_rect(Rect2(0, y, c.size.x, ROW), Color(ACCENT, 0.08))
		c.draw_string(font, Vector2(6, y + 16), EffectTimeline.label(L, i), HORIZONTAL_ALIGNMENT_LEFT, LABEL_W - 10, 12,
			ACCENT if i == _selected else Color("#d8d2e6"))
		var b: Vector2 = EffectTimeline.bar(L)
		var tail: float = EffectTimeline.tail(L)
		var x0: float = _x(b.x)
		var x1: float = maxf(_x(b.y), x0 + 4.0)
		if tail > 0.0:
			c.draw_rect(Rect2(x1, y + 9, _x(b.y + tail) - x1, 6), Color(col, 0.25))
		c.draw_rect(Rect2(x0, y + 4, x1 - x0, ROW - 8), col)
		if EffectTimeline.runs(L):
			c.draw_rect(Rect2(x1 - 3, y + 4, 3, ROW - 8), Color.WHITE)  # the end you can drag
		if L.kind == EffectLayer.Kind.FEEL:
			var bits: PackedStringArray = []
			if L.shake > 0.0:
				bits.append("shake " + str(L.shake))
			if L.hitstop > 0.0:
				bits.append("stop " + str(L.hitstop))
			if L.punch > 0.0:
				bits.append("punch " + str(L.punch))
			if L.flash_time > 0.0:
				bits.append("flash")
			c.draw_string(font, Vector2(x1 + 6, y + 16), " · ".join(bits), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	var ph: float = _x(fmod(float(_fx.call(&"elapsed")), span))  # the playhead
	c.draw_line(Vector2(ph, 14), Vector2(ph, c.size.y), Color(ACCENT, 0.8), 1.0)


func _layer_at(p: Vector2) -> int:
	var i: int = int((p.y - 18.0) / ROW)
	return i if p.y >= 18.0 and i >= 0 and i < _def.layers.size() else -1


func _input_timeline(e: InputEvent) -> void:
	var mb: InputEventMouseButton = e as InputEventMouseButton
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var i: int = _layer_at(mb.position)
			if i < 0:
				return
			var L: EffectLayer = _def.layers[i]
			var b: Vector2 = EffectTimeline.bar(L)
			var end_x: float = maxf(_x(b.y), _x(b.x) + 4.0)
			var mode: String = ""
			if EffectTimeline.runs(L) and absf(mb.position.x - end_x) <= EDGE:
				mode = "end"
			elif mb.position.x >= _x(b.x) - EDGE and mb.position.x <= end_x + EDGE:
				mode = "move"
			_drag = { "i": i, "mode": mode, "x0": mb.position.x, "at": L.at, "duration": L.duration, "moved": false }
		elif not _drag.is_empty():
			_finish_drag()
		_timeline.accept_event()
	elif mm != null:
		if not _drag.is_empty() and _drag.mode != "":
			var L: EffectLayer = _def.layers[_drag.i]
			var dt: float = (mm.position.x - float(_drag.x0)) / _px()
			if _drag.mode == "move":
				L.at = EffectTimeline.moved(_drag.at, dt)
			else:
				L.duration = EffectTimeline.stretched(maxf(float(_drag.duration), EffectTimeline.MIN_DURATION) if _drag.duration > 0.0 else EffectTimeline.bar(L).y - L.at, dt)
			_drag.moved = true
		else:
			var i: int = _layer_at(mm.position)
			var shape: Control.CursorShape = Control.CURSOR_ARROW
			if i >= 0:
				var L: EffectLayer = _def.layers[i]
				var b: Vector2 = EffectTimeline.bar(L)
				var end_x: float = maxf(_x(b.y), _x(b.x) + 4.0)
				if EffectTimeline.runs(L) and absf(mm.position.x - end_x) <= EDGE:
					shape = Control.CURSOR_HSIZE
				elif mm.position.x >= _x(b.x) - EDGE and mm.position.x <= end_x + EDGE:
					shape = Control.CURSOR_MOVE
			_timeline.mouse_default_cursor_shape = shape


## A drag ends: one undo step for the change; a click without a drag picks the layer.
func _finish_drag() -> void:
	var i: int = _drag.i
	var L: EffectLayer = _def.layers[i]
	if _drag.moved:
		var prop: StringName = &"at" if _drag.mode == "move" else &"duration"
		var after: float = L.get(prop)
		var before: float = _drag.at if _drag.mode == "move" else _drag.duration
		L.set(prop, before)
		var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
		ur.create_action("Retime layer %d" % (i + 1) if prop == &"at" else "Layer %d duration" % (i + 1), UndoRedo.MERGE_DISABLE, _def)
		ur.add_do_property(L, prop, after)
		ur.add_undo_property(L, prop, before)
		ur.commit_action()
		view.call(&"mark_edited")
		_info.text = "Layer %d: starts at %.2f s%s" % [i + 1, L.at, (", runs %.2f s" % L.duration) if EffectTimeline.runs(L) else ""]
	_selected = i
	view.call(&"inspect", L, "%s · layer %d" % [path.get_file(), i + 1])
	_drag = {}
	_apply()
