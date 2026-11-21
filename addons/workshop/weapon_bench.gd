@tool
extends "res://addons/workshop/workspace.gd"
## The weapons bench (WS2): drives Live for the open weapon. **Bench in Live** fires it at a dummy
## row; **A/B** adds a second lane below with version B: a copy of this weapon's file (outside
## content/, edited here, then kept over A or dropped) or another weapon. Live sends back DPS, time
## to kill the row, kills, shots and procs per lane, shown side by side (the better one in yellow).
## Every setting is remembered (view.bench) and goes to Live at once.

const ACCENT: Color = Color("#ffd447")
const TEXT: Color = Color("#d8d2e6")
## Readout rows: label, stats key, format, which way is better (1 higher, -1 lower, 0 neither).
const READOUTS: Array[Array] = [
	["DPS now (3 s)", "dps", "%.1f", 1],
	["DPS overall", "dps_all", "%.1f", 1],
	["Row time to kill", "ttk", "%.2f s", -1],
	["  average", "ttk_avg", "%.2f s", -1],
	["Rows killed", "rounds", "%d", 1],
	["Kills", "kills", "%d", 1],
	["Damage", "damage", "%.0f", 1],
	["Shots", "shots", "%d", 0],
]

var _cells: Dictionary = {}  ## "a:key" / "b:key" → Label
var _procs: Array[Label] = []
var _frame: Label
var _b_row: HBoxContainer
var _b_pick: OptionButton
var _b_buttons: HBoxContainer
var _b_note: Label
var _inspect_b: Button
var _keep: ConfirmationDialog
var _b_paths: Array[String] = []  ## the B picker's items after "a copy of this"


func _ready() -> void:
	super()
	if view == null:
		return
	_build_legendary()
	_build_live_row()
	_build_ab()
	_build_row_setup()
	_build_fire()
	_build_loadout()
	_build_readouts()
	view.connect(&"stats", _on_stats)
	_sync_b()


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


# ---------------- Live ----------------

## A legendary's name and caption, in gold, above everything.
func _build_legendary() -> void:
	var w: WeaponDef = _weapon()
	if w == null or not w.legendary:
		return
	var l: Label = _label(self, w.name + ("\n" + w.caption if w.caption != "" else ""))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override(&"font_color", WeaponDef.LEGENDARY_COLOR)


func _build_live_row() -> void:
	var r: HBoxContainer = _row(self)
	_button(r, "Bench in Live", "live", func() -> void:
		if view.call(&"live_on"):
			view.call(&"send_setup")
		else:
			view.call(&"launch_live"))
	_button(r, "Reset", "reload", func() -> void: view.call(&"send", "reset"))
	_button(r, "Surge", "effects", func() -> void: view.call(&"send", "surge"))
	_check(r, "Pause", _opt("paused", false), func(on: bool) -> void: _put("paused", on))
	var speeds: Array[float] = [0.25, 0.5, 1.0, 2.0]
	_label(r, "Speed")
	_pick(r, ["¼×", "½×", "1×", "2×"], speeds.find(float(_opt("time_scale", 1.0))),
		func(i: int) -> void: _put("time_scale", speeds[i]))


# ---------------- A/B ----------------

func _build_ab() -> void:
	var box: VBoxContainer = _section("A/B")
	_b_row = _row(box)
	_check(_b_row, "A/B", _opt("ab", false), func(on: bool) -> void:
		_put("ab", on)
		_sync_b())
	var w: WeaponDef = _weapon()
	_b_paths = []
	for p: String in WorkshopLibrary.files_in("res://content/weapons", "tres"):
		var o: WeaponDef = load(p) as WeaponDef
		if p != path and o != null and w != null and o.slot == w.slot:
			_b_paths.append(p)
	var mode: String = str(_opt("b_mode", "copy"))
	_b_pick = _pick(_b_row, ["B: a copy of this"] + _names(_b_paths).map(func(n: String) -> String: return "B: " + n),
		0 if mode == "copy" else _b_paths.find(mode) + 1, func(i: int) -> void:
			_put("b_mode", "copy" if i == 0 else _b_paths[i - 1])
			_sync_b())
	_b_buttons = _row(box)
	_button(_b_buttons, "Make copy", "things", _make_copy, "Copy this weapon's saved file to B (outside content/)")
	_inspect_b = _button(_b_buttons, "Edit B", "open", _toggle_inspect, "Show B (or A again) in the inspector")
	_button(_b_buttons, "Keep B", "save", func() -> void: _keep.popup_centered(), "Write B over this weapon")
	_button(_b_buttons, "Drop B", "stop", _drop_b, "Delete the copy")
	_b_note = Label.new()
	_b_note.modulate = DIM
	_b_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_b_note)
	_keep = ConfirmationDialog.new()
	_keep.dialog_text = "Write version B over %s?" % path.get_file()
	_keep.confirmed.connect(_keep_b)
	add_child(_keep)


func _b_file() -> String:
	return WorkshopLibrary.b_path(path)


func _b_res() -> Resource:
	return load(_b_file()) if FileAccess.file_exists(_b_file()) else null


func _sync_b() -> void:
	var copy: bool = str(_opt("b_mode", "copy")) == "copy"
	var has: bool = FileAccess.file_exists(_b_file())
	_b_buttons.visible = copy
	for b: Node in _b_buttons.get_children():
		if b is Button and (b as Button).text != "Make copy":
			(b as Button).disabled = not has
	var showing_b: bool = has and view.call(&"inspected") == _b_res()
	_inspect_b.text = "Edit A" if showing_b else "Edit B"
	if not copy:
		_b_note.text = ""
	elif not has:
		_b_note.text = "No copy yet: Make copy, then change B in the inspector and Save it. Live reloads it."
	else:
		_b_note.text = "B is %s. Its projectiles are A's own files: change those and both lanes change." % _b_file()


func _make_copy() -> void:
	var text: String = FileAccess.get_file_as_string(path)
	if text == "":
		return
	DirAccess.make_dir_recursive_absolute(WorkshopLibrary.SCRATCH)
	var f: FileAccess = FileAccess.open(_b_file(), FileAccess.WRITE)
	if f == null:
		_b_note.text = "Couldn't write %s" % _b_file()
		return
	f.store_string(WorkshopLibrary.with_uid(text, ""))
	f.close()
	_refresh_file(_b_file())
	view.call(&"forget_dirty", _b_file())
	if not _opt("ab", false):
		_put("ab", true)
	else:
		view.call(&"send_setup")
	view.call(&"inspect", _b_res(), "B: " + _b_file().get_file())
	_sync_b()


func _toggle_inspect() -> void:
	var b: Resource = _b_res()
	if b != null and view.call(&"inspected") != b:
		view.call(&"inspect", b, "B: " + _b_file().get_file())
	else:
		view.call(&"inspect", _weapon(), path.get_file())
	_sync_b()


func _keep_b() -> void:
	var b: Resource = _b_res()
	if b == null:
		return
	ResourceSaver.save(b, _b_file())  # B's unsaved changes too
	var uid: String = WorkshopLibrary.header_uid(FileAccess.get_file_as_string(path))
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(WorkshopLibrary.with_uid(FileAccess.get_file_as_string(_b_file()), uid))
	f.close()
	_refresh_file(path)
	view.call(&"forget_dirty", path)
	view.call(&"forget_dirty", _b_file())
	view.call(&"inspect", _weapon(), path.get_file())
	view.call(&"send_setup")
	_b_note.text = "Kept: B is now %s (B stays as it is until you drop it)." % path.get_file()


func _drop_b() -> void:
	if view.call(&"inspected") == _b_res():
		view.call(&"inspect", _weapon(), path.get_file())
	DirAccess.remove_absolute(_b_file())
	EditorInterface.get_resource_filesystem().update_file(_b_file())
	view.call(&"forget_dirty", _b_file())
	_put("ab", false)
	_sync_b()


## A file we wrote: the editor's FileSystem learns of it, and a loaded copy takes the new contents.
func _refresh_file(p: String) -> void:
	EditorInterface.get_resource_filesystem().update_file(p)
	if ResourceLoader.has_cached(p):
		load(p).reload_from_file()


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
	_label(r2, "Click in Live")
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
	_label(box, "Carry with it (both lanes)")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	box.add_child(grid)
	for p: String in WorkshopLibrary.files_in("res://content/weapons", "tres"):
		if p == path:
			continue
		var cb: CheckBox = _check(grid, WorkshopLibrary.label(p), (_opt("extras", []) as Array).has(p), func(on: bool) -> void:
			var ex: Array = (_opt("extras", []) as Array).duplicate()
			ex.erase(p)
			if on:
				ex.append(p)
			_put("extras", ex))
		_mark_legendary(cb, p)
	_label(box, "Relics (copies)")
	var rg: GridContainer = GridContainer.new()
	rg.columns = 4
	box.add_child(rg)
	for p: String in WorkshopLibrary.files_in("res://content/relics", "tres"):
		var id: String = WorkshopLibrary.label(p)
		_label(rg, id)
		_spin(rg, float((_opt("relics", {}) as Dictionary).get(id, 0)), 0, 9, 1, func(v: float) -> void:
			var rel: Dictionary = (_opt("relics", {}) as Dictionary).duplicate()
			if v > 0:
				rel[id] = int(v)
			else:
				rel.erase(id)
			_put("relics", rel))


# ---------------- readouts ----------------

func _build_readouts() -> void:
	var box: VBoxContainer = _section("Numbers")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override(&"h_separation", 24)
	box.add_child(grid)
	for h: String in ["", "A", "B"]:
		var l: Label = _label(grid, h)
		l.modulate = DIM
	for row: Array in READOUTS:
		_label(grid, row[0])
		for lane: String in ["a", "b"]:
			var c: Label = _label(grid, "—")
			c.custom_minimum_size.x = 90
			_cells["%s:%s" % [lane, row[1]]] = c
	_label(grid, "Relic procs")
	for lane: String in ["a", "b"]:
		var c: Label = _label(grid, "—")
		c.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.custom_minimum_size.x = 140
		_procs.append(c)
	_frame = Label.new()
	_frame.modulate = DIM
	_frame.text = "Live isn't running."
	box.add_child(_frame)


func _on_stats(d: Dictionary) -> void:
	var a: Dictionary = d.get("a", {})
	var b: Dictionary = d.get("b", {})
	for row: Array in READOUTS:
		var key: String = row[1]
		for lane: String in ["a", "b"]:
			var s: Dictionary = a if lane == "a" else b
			var c: Label = _cells["%s:%s" % [lane, key]]
			c.text = (row[2] as String) % s[key] if s.has(key) else "—"
			c.add_theme_color_override(&"font_color", TEXT)
		var better: int = row[3]
		if better != 0 and a.has(key) and b.has(key) and float(a[key]) != float(b[key]):
			var a_wins: bool = (float(a[key]) > float(b[key])) == (better > 0)
			if key.begins_with("ttk") and (float(a[key]) == 0.0 or float(b[key]) == 0.0):
				continue  # no round finished yet on one side
			(_cells[("a:" if a_wins else "b:") + key] as Label).add_theme_color_override(&"font_color", ACCENT)
	for i: int in 2:
		var p: Dictionary = (a if i == 0 else b).get("procs", {})
		var parts: PackedStringArray = []
		for id: Variant in p:
			parts.append("%s %d" % [id, p[id]])
		_procs[i].text = ", ".join(parts) if not parts.is_empty() else ("—" if (a if i == 0 else b).is_empty() else "none")
	_frame.text = "Live: %.2f ms a frame, %d fps, %.1f s since the last reset" % [float(d.get("frame_ms", 0.0)),
		int(d.get("fps", 0)), float(a.get("time", 0.0))]
