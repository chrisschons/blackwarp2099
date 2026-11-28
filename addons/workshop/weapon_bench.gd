@tool
extends "res://addons/workshop/workspace.gd"
## The weapons bench (WS2): drives Demo for the open weapon (the toolbar's Demo launches it), which
## fires it at a dummy row. Demo sends back DPS, time to kill the row, kills, shots and procs.
## Every setting is remembered (view.bench) and goes to Demo at once. Surge, Pause and the view
## are in the toolbar (workshop_view.gd). (A/B was removed in WS-R1.)

const ACCENT: Color = Color("#ffd447")
const CELL: float = 160.0  ## a loadout column's narrowest (they share the width equally)
## Readout rows: label, stats key, format.
const READOUTS: Array[Array] = [
	["DPS now (3 s)", "dps", "%.1f"],
	["DPS overall", "dps_all", "%.1f"],
	["Row time to kill", "ttk", "%.2f s"],
	["  average", "ttk_avg", "%.2f s"],
	["Rows killed", "rounds", "%d"],
	["Kills", "kills", "%d"],
	["Damage", "damage", "%.0f"],
	["Shots", "shots", "%d"],
]

var _cells: Dictionary = {}  ## stats key → Label
var _procs: Label
var _frame: Label


func _ready() -> void:
	super()
	if view == null:
		return
	_build_legendary()
	_build_demo_row()
	_build_row_setup()
	_build_fire()
	_build_loadout()
	_build_readouts()
	view.connect(&"stats", _on_stats)
	if view.call(&"demo_on"):
		view.call(&"send_setup")  # Demo benches the weapon that's open


# ---------------- settings ----------------

func _opt(key: String, default: Variant) -> Variant:
	return (view.get(&"bench") as Dictionary).get(key, default)


func _put(key: String, value: Variant) -> void:
	(view.get(&"bench") as Dictionary)[key] = value
	view.call(&"save_bench")
	view.call(&"send_setup")


func _weapon() -> WeaponDef:
	return load(path) as WeaponDef if ResourceLoader.exists(path) else null


func _section(title: String) -> VBoxContainer:
	var l: Label = Label.new()
	l.text = title
	l.add_theme_color_override(&"font_color", ACCENT)
	add_child(l)
	var box: VBoxContainer = VBoxContainer.new()
	add_child(box)
	return box


func _row(parent: Control) -> HBoxContainer:
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override(&"separation", 8)
	parent.add_child(r)
	return r


func _label(parent: Control, text: String) -> Label:
	var l: Label = Label.new()
	l.text = text
	parent.add_child(l)
	return l


func _pick(parent: Control, items: Array, selected: int, f: Callable) -> OptionButton:
	var o: OptionButton = OptionButton.new()
	for it: Variant in items:
		o.add_item(str(it))
	o.select(clampi(selected, 0, maxi(0, items.size() - 1)))
	o.item_selected.connect(f)
	parent.add_child(o)
	return o


func _check(parent: Control, text: String, on: bool, f: Callable) -> CheckBox:
	var c: CheckBox = CheckBox.new()
	c.text = text
	c.button_pressed = on
	c.toggled.connect(f)
	parent.add_child(c)
	return c


func _spin(parent: Control, value: float, lo: float, hi: float, step: float, f: Callable) -> SpinBox:
	var s: SpinBox = SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = value
	s.value_changed.connect(f)
	parent.add_child(s)
	return s


## A legendary's name in gold, its caption as the tooltip.
static func _mark_legendary(c: Control, p: String) -> void:
	var w: WeaponDef = load(p) as WeaponDef
	if c == null or w == null or not w.legendary:
		return
	c.tooltip_text = w.caption
	for k: StringName in [&"font_color", &"font_pressed_color", &"font_hover_color", &"font_hover_pressed_color"]:
		c.add_theme_color_override(k, WeaponDef.LEGENDARY_COLOR)


static func _names(paths: Array) -> Array:
	return paths.map(func(p: String) -> String: return WorkshopLibrary.label(p))


# ---------------- Demo ----------------

## A legendary's name and caption, in gold, above everything.
func _build_legendary() -> void:
	var w: WeaponDef = _weapon()
	if w == null or not w.legendary:
		return
	var l: Label = _label(self, w.name + ("\n" + w.caption if w.caption != "" else ""))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override(&"font_color", WeaponDef.LEGENDARY_COLOR)


func _build_demo_row() -> void:
	var r: HBoxContainer = _row(self)
	_button(r, "Reset numbers", "reload", func() -> void: view.call(&"send", "reset"), "Zero the numbers and bring the row back")
	var speeds: Array[float] = [0.25, 0.5, 1.0, 2.0]
	_label(r, "Speed")
	_pick(r, ["¼×", "½×", "1×", "2×"], speeds.find(float(_opt("time_scale", 1.0))),
		func(i: int) -> void: _put("time_scale", speeds[i]))


# ---------------- the row and firing ----------------

func _build_row_setup() -> void:
	var box: VBoxContainer = _section("Dummy row")
	var r: HBoxContainer = _row(box)
	var enemies: Array = WorkshopLibrary.files_in("res://content/enemies", "tres")
	var cur: String = str(_opt("enemy", "res://content/enemies/dummy.tres"))
	_pick(r, _names(enemies), enemies.find(cur), func(i: int) -> void: _put("enemy", enemies[i]))
	_label(r, "×")
	_spin(r, float(_opt("count", 5)), 1, 20, 1, func(v: float) -> void: _put("count", int(v)))
	var shapes: Array[String] = ["wall", "line"]
	_pick(r, ["Wall (across)", "Line (along)"], shapes.find(str(_opt("shape", "wall"))),
		func(i: int) -> void: _put("shape", shapes[i]))
	_label(r, "at")
	_spin(r, float(_opt("distance", 450.0)), 60, 1800, 25, func(v: float) -> void: _put("distance", v))


func _build_fire() -> void:
	var box: VBoxContainer = _section("Firing")
	var r: HBoxContainer = _row(box)
	_check(r, "Auto-fire", _opt("auto", true), func(on: bool) -> void: _put("auto", on))
	var w: WeaponDef = _weapon()
	if w != null and w.slot == WeaponDef.Slot.SPECIAL:
		_label(r, "Release")
		_pick(r, ["Tap", "Half charge", "Full charge"], int(_opt("charge", 2)), func(i: int) -> void: _put("charge", i))
	_check(r, "Trajectory", _opt("trajectory", true), func(on: bool) -> void: _put("trajectory", on))
	var r2: HBoxContainer = _row(box)
	_label(r2, "Click in Demo")
	var items: Array[Dictionary] = [{}]
	var labels: Array = ["Nothing"]
	for p: String in WorkshopLibrary.files_in("res://content/enemies", "tres"):
		items.append({ "kind": "enemy", "path": p })
		labels.append("Place " + WorkshopLibrary.label(p))
	for p: String in WorkshopLibrary.files_in("res://content/statuses", "tres"):
		items.append({ "kind": "status", "path": p })
		labels.append("Status: " + WorkshopLibrary.label(p))
	for p: String in WorkshopLibrary.files_in("res://content/effects", "tres"):
		items.append({ "kind": "effect", "path": p })
		labels.append("Effect: " + WorkshopLibrary.label(p))
	var cur: Dictionary = _opt("click", {})
	_pick(r2, labels, items.find(cur), func(i: int) -> void: _put("click", items[i]))


# ---------------- loadout (folds away) ----------------

func _build_loadout() -> void:
	var head: Button = Button.new()
	head.flat = true
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.text = "Loadout: heavy, carry with it, relics"
	head.add_theme_color_override(&"font_color", ACCENT)
	add_child(head)
	var box: VBoxContainer = VBoxContainer.new()
	box.visible = _opt("fold_loadout", false)
	head.icon = ICONS.get_icon("down" if box.visible else "right", DIM)
	add_child(box)
	head.pressed.connect(func() -> void:
		box.visible = not box.visible
		head.icon = ICONS.get_icon("down" if box.visible else "right", DIM)
		(view.get(&"bench") as Dictionary)["fold_loadout"] = box.visible
		view.call(&"save_bench"))
	var r: HBoxContainer = _row(box)
	_label(r, "Heavy (L)")
	var heavies: Array = WorkshopLibrary.files_in("res://content/heavies", "tres")
	_pick(r, _names(heavies), heavies.find(str(_opt("heavy", "res://content/heavies/punch.tres"))),
		func(i: int) -> void: _put("heavy", heavies[i]))
	# Three columns, Primary | Special | Relic: a third of the width each (stretch 1:1:1), never under CELL.
	var cols: HBoxContainer = HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override(&"separation", 24)
	box.add_child(cols)
	var weapons: Array = WorkshopLibrary.files_in("res://content/weapons", "tres")
	for slot: Array in [[WeaponDef.Slot.PRIMARY, "Primary"], [WeaponDef.Slot.SPECIAL, "Special"]]:
		var col: VBoxContainer = _column(cols, slot[1])
		for p: String in weapons:
			var w: WeaponDef = load(p) as WeaponDef
			if p == path or w == null or w.slot != slot[0]:
				continue
			var cb: CheckBox = _check(col, WorkshopLibrary.label(p), (_opt("extras", []) as Array).has(p), func(on: bool) -> void:
				var ex: Array = (_opt("extras", []) as Array).duplicate()
				ex.erase(p)
				if on:
					ex.append(p)
				_put("extras", ex))
			cb.clip_text = true
			_mark_legendary(cb, p)
	var rel_col: VBoxContainer = _column(cols, "Relic (copies)")
	for p: String in WorkshopLibrary.files_in("res://content/relics", "tres"):
		var id: String = WorkshopLibrary.label(p)
		var cell: HBoxContainer = HBoxContainer.new()
		rel_col.add_child(cell)
		var l: Label = _label(cell, id)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		l.tooltip_text = id
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		_spin(cell, float((_opt("relics", {}) as Dictionary).get(id, 0)), 0, 9, 1, func(v: float) -> void:
			var rel: Dictionary = (_opt("relics", {}) as Dictionary).duplicate()
			if v > 0:
				rel[id] = int(v)
			else:
				rel.erase(id)
			_put("relics", rel))


## A loadout column under its heading: an equal share of the width, at least CELL.
func _column(parent: Control, title: String) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size.x = CELL
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = 1.0
	parent.add_child(col)
	var l: Label = _label(col, title)
	l.modulate = DIM
	return col


# ---------------- readouts ----------------

func _build_readouts() -> void:
	var box: VBoxContainer = _section("Numbers")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 24)
	box.add_child(grid)
	for row: Array in READOUTS:
		_label(grid, row[0])
		var c: Label = _label(grid, "—")
		c.custom_minimum_size.x = 90
		_cells[row[1]] = c
	_label(grid, "Relic procs")
	_procs = _label(grid, "—")
	_procs.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_procs.custom_minimum_size.x = 140
	_frame = Label.new()
	_frame.modulate = DIM
	_frame.visible = false  # until Demo sends numbers (the toolbar's dot says whether it runs)
	box.add_child(_frame)


func _on_stats(d: Dictionary) -> void:
	var a: Dictionary = d.get("bench", {})
	for row: Array in READOUTS:
		var key: String = row[1]
		(_cells[key] as Label).text = (row[2] as String) % a[key] if a.has(key) else "—"
	var p: Dictionary = a.get("procs", {})
	var parts: PackedStringArray = []
	for id: Variant in p:
		parts.append("%s %d" % [id, p[id]])
	_procs.text = ", ".join(parts) if not parts.is_empty() else ("—" if a.is_empty() else "none")
	_frame.visible = true
	_frame.text = "Demo: %.2f ms a frame, %d fps, %.1f s since the last reset" % [float(d.get("frame_ms", 0.0)),
		int(d.get("fps", 0)), float(a.get("time", 0.0))]
