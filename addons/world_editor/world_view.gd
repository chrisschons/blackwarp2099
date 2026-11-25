@tool
extends VBoxContainer
## The World tab: the world map (world_map.gd) and, beside it, a panel where everything is
## edited. With a room selected: its name, size, view, colour and kind (Normal / Peaceful); its entrances (id, facing); its
## exits (door or edge, where they lead, which entrance there); + exit, + entrance; a two-way
## passage to another room; open its scene. With none selected: the world, and New room.
## Save writes the changed rooms and content/world.tres. A room that's open in the editor is
## skipped (close it and Save again), so the editor never saves its old copy over the new one.

const DIM: Color = Color("#9a92ae")
const ENTRANCE_COLOR: Color = Color("#35e0c0")
const EXIT_COLOR: Color = Color("#ff3f7f")

var model: WorldModel
var _map: Control
var _side: VBoxContainer
var _status: Label
var _save: Button


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar: HBoxContainer = HBoxContainer.new()
	add_child(bar)
	_save = _tool_button(bar, "Save", "Save", _do_save, "Write the changed areas and content/world.tres")
	_tool_button(bar, "Reload", "Reload", _reload, "Drop unsaved changes and read everything again")
	_tool_button(bar, "Frame all", "DistractionFree", func() -> void: _map.frame_all(), "Show every area (F on the map)")
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.modulate = DIM
	bar.add_child(_status)

	var split: HSplitContainer = HSplitContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(split)
	_map = load("res://addons/world_editor/world_map.gd").new()
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	split.add_child(_map)
	_map.selected.connect(func(_id: StringName) -> void: _build_side())
	_map.moved.connect(func(id: StringName, pos: Vector2) -> void:
		model.move(id, pos)
		_changed(false))
	_map.room_resized.connect(func(id: StringName, to: Vector2) -> void:
		model.resize(id, to)
		_changed())
	_map.open_requested.connect(_open)
	_map.pieces_changed.connect(func(_id: StringName) -> void: _changed())

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size.x = 340
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_END
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for s: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + s, 10)
	scroll.add_child(margin)
	_side = VBoxContainer.new()
	_side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_side.add_theme_constant_override("separation", 6)
	margin.add_child(_side)
	_reload()
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().filesystem_changed.connect(_on_files_changed)


func _exit_tree() -> void:
	if Engine.is_editor_hint():
		var fs: EditorFileSystem = EditorInterface.get_resource_filesystem()
		if fs.filesystem_changed.is_connected(_on_files_changed):
			fs.filesystem_changed.disconnect(_on_files_changed)
	if model != null:
		model.free_rooms()


## A room's scene was deleted in the FileSystem dock: reload (keeping the selection) unless there
## are unsaved changes, which a reload would drop.
func _on_files_changed() -> void:
	if model == null or not model.scenes_changed():
		return
	if not model.dirty.is_empty() or model.world_dirty:
		_say("An area's file was deleted. Reload to drop it from the world (unsaved changes go).")
		return
	var keep: StringName = _map.selection
	_reload(false)
	if model.rooms.has(keep):
		_map.selection = keep
		_build_side()


func _reload(frame: bool = true) -> void:
	if model != null:
		model.free_rooms()
	model = WorldModel.new()
	model.load_all()
	_map.model = model
	_map.selection = &""
	_build_side()
	_map.queue_redraw()
	if frame:
		_map.frame_all.call_deferred()
	_say("%d areas, %d exits" % [model.ids().size(), model.links().size()])
	_save.text = "Save"
	if not model.missing.is_empty():
		_save.text = "Save*"
		_say("Dropped %s (file gone). Save to update world.tres." % ", ".join(model.missing))


## After an edit: redraw, and rebuild the panel (not while typing in it: `side` false).
func _changed(side: bool = true) -> void:
	_map.queue_redraw()
	if side:
		_build_side()
	var n: int = model.dirty.size()
	_save.text = "Save*" if n > 0 or model.world_dirty else "Save"
	if n > 0:
		_say("%d area%s changed" % [n, "" if n == 1 else "s"])


func _say(text: String) -> void:
	_status.text = "  " + text


# ---------------- the side panel ----------------

func _build_side() -> void:
	for c: Node in _side.get_children():
		_side.remove_child(c)
		c.queue_free()
	var id: StringName = _map.selection
	if _map.group.size() > 1:
		_build_group()
	elif id == &"" or not model.rooms.has(id):
		_build_world()
	else:
		_build_room(id)


func _build_world() -> void:
	_heading("World")
	_note("%d areas, %d exits. Click an area to edit it; drag to move it; double-click to open it. Shift-click to select several. Drag a selected area's right / bottom edge to resize it (snaps to 100)." % [model.ids().size(), model.links().size()])
	_heading("New area")
	var id_edit: LineEdit = LineEdit.new()
	id_edit.placeholder_text = "id, e.g. upper-mines"
	_side.add_child(id_edit)
	var make: Button = Button.new()
	make.text = "Create from template"
	make.tooltip_text = "A new area from areas/_template.tscn, in the middle of the map view"
	var create: Callable = func() -> void:
		var nid: String = id_edit.text.strip_edges()
		if not WorldModel.valid_id(nid):
			_say("New area: lower case, words joined by -  (e.g. upper-mines)")
			return
		if model.rooms.has(StringName(nid)) or ResourceLoader.exists(model.scene_path(StringName(nid))):
			_say("New area: %s already exists" % nid)
			return
		var middle: Vector2 = _map.to_map(_map.size / 2.0)
		model.new_room(StringName(nid), middle - Vector2(120, 60))
		_map.selection = StringName(nid)
		_changed()
	make.pressed.connect(create)
	id_edit.text_submitted.connect(func(_t: String) -> void: create.call())
	_side.add_child(make)


## Several rooms shift-clicked: which, and how to move them.
func _build_group() -> void:
	_heading("%d areas selected" % _map.group.size())
	for g: StringName in _map.group:
		var l: Label = Label.new()
		l.text = String(g) + ("  •" if model.dirty.has(g) else "")
		l.modulate = Color.WHITE if g == _map.selection else DIM
		_side.add_child(l)
	_note("Drag any of them to move them all. Shift-click one to drop it; click one to edit just it.")


func _build_room(id: StringName) -> void:
	var r: Area = model.room(id)
	var head: HBoxContainer = HBoxContainer.new()
	var title: Label = Label.new()
	title.text = String(id) + ("  •" if model.dirty.has(id) else "")
	title.add_theme_font_size_override("font_size", 18)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var open: Button = Button.new()
	open.text = "Open area"
	open.pressed.connect(func() -> void: _open(id))
	head.add_child(open)
	_side.add_child(head)

	# The room itself
	var name_edit: LineEdit = LineEdit.new()
	name_edit.text = r.title
	name_edit.placeholder_text = "its name in pickers"
	var w: SpinBox = _spin(200, 20000, 10, r.size.x)
	var h: SpinBox = _spin(200, 20000, 10, r.size.y)
	var view: SpinBox = _spin(200, 2000, 10, r.view)
	var apply: Callable = func(_v: Variant = null) -> void:
		model.set_room(id, name_edit.text, Vector2(w.value, h.value), view.value)
		_changed(false)
	name_edit.text_submitted.connect(apply)
	name_edit.focus_exited.connect(apply)
	for s: SpinBox in [w, h, view]:
		s.value_changed.connect(apply)
	_field("Name", name_edit)
	var size_row: HBoxContainer = HBoxContainer.new()
	size_row.add_child(w)
	var x_label: Label = Label.new()
	x_label.text = "×"
	size_row.add_child(x_label)
	size_row.add_child(h)
	_field("Size", size_row)
	_field("View", view)
	var color: ColorPickerButton = ColorPickerButton.new()
	color.color = model.color_of(id)
	color.custom_minimum_size = Vector2(60, 26)
	color.edit_alpha = false
	color.color_changed.connect(func(c: Color) -> void:
		model.set_color(id, c)
		_changed(false))
	_field("Colour", color)
	var kind: OptionButton = OptionButton.new()
	kind.add_item("Normal", Area.Category.NORMAL)
	kind.add_item("Peaceful", Area.Category.PEACEFUL)
	kind.select(kind.get_item_index(model.category_of(id)))
	kind.tooltip_text = "Normal: everything goes.\nPeaceful: no shooting or specials (heavies are fine), and no enemies spawn."
	kind.item_selected.connect(func(k: int) -> void:
		model.set_category(id, kind.get_item_id(k) as Area.Category)
		_changed())
	_field("Kind", kind)

	# Entrances
	_heading("Entrances", ENTRANCE_COLOR)
	var es: Array[Entrance] = model.entrances(id)
	for i: int in es.size():
		var row: HBoxContainer = HBoxContainer.new()
		var eid: LineEdit = LineEdit.new()
		eid.text = String(es[i].id)
		if _map._is_piece(id, "entrance", i):  # selected on the map
			eid.add_theme_color_override(&"font_color", ENTRANCE_COLOR)
		eid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		eid.custom_minimum_size.x = 60
		var rename: Callable = func(_t: Variant = null) -> void:
			if eid.text.strip_edges() != "" and StringName(eid.text.strip_edges()) != model.entrances(id)[i].id:
				model.rename_entrance(id, i, StringName(eid.text.strip_edges()))
				_changed()
		eid.text_submitted.connect(rename)
		eid.focus_exited.connect(rename)
		row.add_child(eid)
		var face: OptionButton = OptionButton.new()
		face.add_item("faces →", 0)
		face.add_item("faces ←", 1)
		face.select(0 if es[i].face >= 0 else 1)
		face.item_selected.connect(func(k: int) -> void:
			model.set_face(id, i, 1 if k == 0 else -1)
			_changed(false))
		row.add_child(face)
		row.add_child(_x("Remove this entrance (exits that led here go to the area's first)", func() -> void:
			model.remove_entrance(id, i)
			_changed()))
		_side.add_child(row)
	_add_button("+ Entrance", func() -> void:
		model.add_entrance(id)
		_changed())

	# Exits
	_heading("Exits", EXIT_COLOR)
	var xs: Array[Exit] = model.exits(id)
	for i: int in xs.size():
		_exit_rows(id, i, xs[i])
	_add_button("+ Exit (a door, leading nowhere yet)", func() -> void:
		model.add_exit(id)
		_changed())

	# Passage
	_heading("Two-way passage")
	_note("An exit and an entrance in each area, on the sides facing each other on the map, leading both ways.")
	var to: OptionButton = OptionButton.new()
	to.clip_text = true
	to.fit_to_longest_item = false
	for other: StringName in model.ids():
		if other != id:
			to.add_item(String(other))
	var row2: HBoxContainer = HBoxContainer.new()
	to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(to)
	var add: Button = Button.new()
	add.text = "Add"
	add.pressed.connect(func() -> void:
		if to.selected < 0:
			return
		model.add_passage(id, StringName(to.get_item_text(to.selected)))
		_changed())
	row2.add_child(add)
	_side.add_child(row2)


func _exit_rows(id: StringName, i: int, x: Exit) -> void:
	var box: VBoxContainer = VBoxContainer.new()
	var top: HBoxContainer = HBoxContainer.new()
	var kind: OptionButton = OptionButton.new()
	kind.add_item("Door", 0)
	kind.add_item("Edge", 1)
	kind.select(0 if x.door else 1)
	kind.tooltip_text = "Door: drawn, the prompt over it. Edge: a band along the nearest edge."
	kind.item_selected.connect(func(k: int) -> void:
		model.set_door(id, i, k == 0)
		_changed())
	top.add_child(kind)
	var where: Label = Label.new()
	where.text = "at %d, %d" % [x.position.x, x.position.y]
	where.modulate = DIM
	if _map._is_piece(id, "exit", i):  # selected on the map
		where.text += "   ◂ selected"
		where.modulate = Color.WHITE
	where.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(where)
	top.add_child(_x("Remove this exit", func() -> void:
		model.remove_exit(id, i)
		_changed()))
	box.add_child(top)

	var lead: HBoxContainer = HBoxContainer.new()
	var arrow: Label = Label.new()
	arrow.text = "→"
	lead.add_child(arrow)
	var room_pick: OptionButton = OptionButton.new()
	room_pick.add_item("(nowhere)")
	var others: Array[StringName] = model.ids()
	for other: StringName in others:
		room_pick.add_item(String(other))
	if x.to != &"" and not model.rooms.has(x.to):  # leads to a room that doesn't exist
		room_pick.add_item("%s (missing)" % x.to)
		room_pick.select(room_pick.item_count - 1)
	else:
		room_pick.select(others.find(x.to) + 1)
	room_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_pick.clip_text = true
	room_pick.fit_to_longest_item = false
	room_pick.custom_minimum_size.x = 60
	lead.add_child(room_pick)
	var at_pick: OptionButton = OptionButton.new()
	at_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	at_pick.clip_text = true
	at_pick.fit_to_longest_item = false
	at_pick.custom_minimum_size.x = 60
	if model.rooms.has(x.to):
		var es: Array[Entrance] = model.entrances(x.to)
		for e: Entrance in es:
			at_pick.add_item(String(e.id))
		at_pick.select(maxi(0, es.map(func(e: Entrance) -> StringName: return e.id).find(x.at)))
	else:
		at_pick.disabled = true
	lead.add_child(at_pick)
	room_pick.item_selected.connect(func(k: int) -> void:
		if k == 0 or k > others.size():
			model.set_target(id, i, &"", &"")
		else:
			var target: StringName = others[k - 1]
			var es2: Array[Entrance] = model.entrances(target)
			model.set_target(id, i, target, es2[0].id if not es2.is_empty() else &"")
		_changed())
	at_pick.item_selected.connect(func(k: int) -> void:
		model.set_target(id, i, x.to, StringName(at_pick.get_item_text(k)))
		_changed(false))
	box.add_child(lead)
	box.add_child(HSeparator.new())
	_side.add_child(box)


# ---------------- small parts ----------------

func _heading(text: String, col: Color = Color.WHITE) -> void:
	var l: Label = Label.new()
	l.text = text.to_upper()
	l.modulate = col
	l.add_theme_font_size_override("font_size", 12)
	if _side.get_child_count() > 0:
		_side.add_child(HSeparator.new())
	_side.add_child(l)


func _note(text: String) -> void:
	var l: Label = Label.new()
	l.text = text
	l.modulate = DIM
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_side.add_child(l)


func _field(label: String, control: Control) -> void:
	var row: HBoxContainer = HBoxContainer.new()
	var l: Label = Label.new()
	l.text = label
	l.custom_minimum_size.x = 60
	row.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	_side.add_child(row)


func _spin(lo: float, hi: float, step: float, v: float) -> SpinBox:
	var s: SpinBox = SpinBox.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = v
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s


func _x(tip: String, fn: Callable) -> Button:
	var b: Button = Button.new()
	b.text = "×"
	b.tooltip_text = tip
	b.flat = true
	b.pressed.connect(fn)
	return b


func _add_button(text: String, fn: Callable) -> void:
	var b: Button = Button.new()
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.pressed.connect(fn)
	_side.add_child(b)


func _tool_button(bar: HBoxContainer, text: String, icon: String, fn: Callable, tip: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.flat = true
	if Engine.is_editor_hint() and EditorInterface.get_editor_theme() != null:
		b.icon = EditorInterface.get_editor_theme().get_icon(icon, &"EditorIcons")
	b.pressed.connect(fn)
	bar.add_child(b)
	return b


# ---------------- saving and opening ----------------

func _do_save() -> void:
	var open: Array[String] = []
	if Engine.is_editor_hint():
		open.assign(EditorInterface.get_open_scenes())
	var skipped: Array[StringName] = model.save(open)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_changed()
	if skipped.is_empty():
		_say("Saved")
	else:
		_say("Saved, except %s: open in the editor. Close it (or them) and Save again." % ", ".join(skipped))


func _open(id: StringName) -> void:
	if not Engine.is_editor_hint():
		return
	if model.dirty.has(id):
		_say("%s has unsaved changes here: Save first, then open it" % id)
		return
	EditorInterface.open_scene_from_path(model.scene_path(id))
	EditorInterface.set_main_screen_editor("2D")
