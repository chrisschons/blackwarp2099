@tool
extends VBoxContainer
## The World tab: the world map (world_map.gd) and, beside it, a panel where everything is
## edited. With a room selected: its name, size, view, colour and kind (Normal / Peaceful); its
## connections ("Door → down": kind, where it leads, which entrance there, and the entrance here
## its way back arrives at); a new two-way connection; its other entrances; open its scene. With none selected: the world, and New room.
## Save writes the changed rooms and content/world.tres. A room that's open in the editor is
## skipped (close it and Save again), so the editor never saves its old copy over the new one.
## Undo / Redo (the buttons, or Ctrl/Cmd+Z and Ctrl/Cmd+Shift+Z) step back through every edit made
## here since the last Reload. The Select, Door and Edge tools pick what dragging on the map does.

const DIM: Color = Color("#9a92ae")
const ENTRANCE_COLOR: Color = Color("#35e0c0")
const EXIT_COLOR: Color = Color("#ff3f7f")

var model: WorldModel
var _map: Control
var _side: VBoxContainer
var _status: Label
var _save: Button
var _undo_b: Button
var _redo_b: Button
var _tools: Dictionary = {}  ## tool name → its toggle button


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar: HBoxContainer = HBoxContainer.new()
	add_child(bar)
	_save = _tool_button(bar, "Save", "Save", _do_save, "Write the changed areas and content/world.tres")
	_tool_button(bar, "Reload", "Reload", _reload, "Drop unsaved changes and read everything again")
	_tool_button(bar, "Frame all", "DistractionFree", func() -> void: _map.frame_all(), "Show every area (F on the map)")
	_undo_b = _tool_button(bar, "Undo", "", _do_undo, "Undo the last edit here (Ctrl/Cmd+Z)")
	_redo_b = _tool_button(bar, "Redo", "", _do_redo, "Redo (Ctrl/Cmd+Shift+Z)")
	bar.add_child(VSeparator.new())
	var group: ButtonGroup = ButtonGroup.new()
	for t: Array in [["select", "Select", "ToolSelect", "Select, move and resize areas; drag nodes; click a connection to pick it (V)"],
			["area", "Area", "", "Drag a box on the map: a new area that size, untitled-area-1 and on (A). It's only written when you Save"],
			["door", "Door", "", "Drag from one area to another: a door in each, leading both ways (D). Doors can then be dragged anywhere; red when out of their area"],
			["edge", "Edge", "", "Drag from one area to another: an edge exit filling the nearest edge of each, leading both ways (E)"]]:
		var b: Button = _tool_button(bar, t[1], t[2], func() -> void: _map.tool = t[0], t[3])
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = t[0] == "select"
		_tools[t[0]] = b
	bar.add_child(VSeparator.new())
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
	_map.selected.connect(func(_id: StringName) -> void:
		model.end_merge()
		_build_side())
	_map.tool_changed.connect(func(t: String) -> void:
		if _tools.has(t):
			_tools[t].set_pressed_no_signal(true))
	_map.undo_requested.connect(_do_undo)
	_map.redo_requested.connect(_do_redo)
	_map.said.connect(_say)
	_map.moved.connect(func(id: StringName, pos: Vector2) -> void:
		model.move(id, pos)
		_changed(false))
	_map.room_resized.connect(func(id: StringName, to: Vector2) -> void:
		model.resize(id, to)  # (the map made the undo step when the drag began)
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
	if model == null:
		return
	if not model.scenes_changed():
		if _map.selection == &"" and _map.group.size() <= 1:
			_build_side()  # the "Add existing area" list may have changed
		return
	if not model.dirty.is_empty() or model.world_dirty:
		_say("An area's file was renamed or deleted. Reload to follow it (unsaved changes go).")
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
	_undo_b.disabled = not model.can_undo()
	_redo_b.disabled = true
	var said: PackedStringArray = []
	for old: StringName in model.renamed:
		said.append("%s → %s" % [old, model.renamed[old]])
	if not said.is_empty():
		said = ["Renamed " + ", ".join(said) + " (file renamed)"]
	if not model.missing.is_empty():
		said.append("Dropped %s (file gone)" % ", ".join(model.missing))
	if model.fitted > 0:
		said.append("Fitted %d edge exit%s to their edges (Undo puts them back)" % [model.fitted, "" if model.fitted == 1 else "s"])
	_update_save()
	if not said.is_empty():
		_say(". ".join(said) + ". Save to update world.tres.")


## After an edit: redraw, and rebuild the panel (not while typing in it: `side` false).
func _changed(side: bool = true) -> void:
	_map.queue_redraw()
	if side:
		_build_side()
	var n: int = model.dirty.size()
	_update_save()
	_undo_b.disabled = not model.can_undo()
	_redo_b.disabled = not model.can_redo()
	if n > 0:
		_say("%d area%s changed" % [n, "" if n == 1 else "s"])


## Save is on only when something can be written: a changed area that isn't open in the editor
## (Save skips those), or the world. Checked after each edit and when the tab is shown again (a
## scene may have been closed meanwhile).
func _update_save() -> void:
	if model == null or _save == null:
		return
	var open: Array[String] = []
	if Engine.is_editor_hint():
		open.assign(EditorInterface.get_open_scenes())
	var blocked: Array[String] = []
	var can: int = 0
	for id: StringName in model.dirty:
		if open.has(model.scene_path(id)):
			blocked.append(String(id))
		else:
			can += 1
	_save.disabled = can == 0 and not model.world_dirty
	_save.text = "Save" if _save.disabled else "Save*"
	if not blocked.is_empty():
		_save.tooltip_text = "Open in the editor, so not saved until closed: %s" % ", ".join(blocked)
	elif _save.disabled:
		_save.tooltip_text = "Nothing to save"
	else:
		_save.tooltip_text = "Write the changed areas and content/world.tres"


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_visible_in_tree():
		_update_save()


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
	_note("%d areas | %d exits" % [model.ids().size(), model.links().size()])
	_note("Select (V) Door (D) Edge (E)")
	_heading("Add existing area")
	var free_scenes: Array = model.unlisted().keys()
	if free_scenes.is_empty():
		_note("Every area scene in areas/ is on the map.")
		return
	free_scenes.sort()
	var pick: OptionButton = OptionButton.new()
	for nid: StringName in free_scenes:
		pick.add_item(String(nid))
	_side.add_child(pick)
	var add: Button = Button.new()
	add.text = "Add to map"
	add.tooltip_text = "Puts that scene from areas/ on the map, in the middle of the view"
	add.pressed.connect(func() -> void:
		var nid: StringName = StringName(pick.get_item_text(pick.selected))
		var middle: Vector2 = _map.to_map(_map.size / 2.0)
		model.checkpoint("Add existing area")
		model.add_existing(nid, middle - Vector2(120, 60))
		_map.selection = nid
		_changed())
	_side.add_child(add)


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
		model.checkpoint("Edit area", "room:" + String(id))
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
		model.checkpoint("Colour", "color:" + String(id))
		model.set_color(id, c)
		_changed(false))
	_field("Colour", color)
	var kind: OptionButton = OptionButton.new()
	kind.add_item("Normal", Area.Category.NORMAL)
	kind.add_item("Peaceful", Area.Category.PEACEFUL)
	kind.select(kind.get_item_index(model.category_of(id)))
	kind.tooltip_text = "Normal: everything goes.\nPeaceful: no shooting or specials (heavies are fine), and no enemies spawn."
	kind.item_selected.connect(func(k: int) -> void:
		model.checkpoint("Kind")
		model.set_category(id, kind.get_item_id(k) as Area.Category)
		_changed())
	_field("Kind", kind)

	# Connections: each exit, and the entrance here its way back arrives at
	_heading("Connections", EXIT_COLOR)
	var xs: Array[Exit] = model.exits(id)
	var paired: Array[Entrance] = []
	for i: int in xs.size():
		var back: Entrance = model.arrival_for(id, i)
		if back != null:
			paired.append(back)
		_connection_rows(id, i, xs[i], back)
	if xs.is_empty():
		_note("None yet: drag to another area with the Door or Edge tool, or add one here.")
	var to: OptionButton = OptionButton.new()
	to.clip_text = true
	to.fit_to_longest_item = false
	for other: StringName in model.ids():
		if other != id:
			to.add_item(String(other))
	var add_row: HBoxContainer = HBoxContainer.new()
	var add_label: Label = Label.new()
	add_label.text = "+ two-way to"
	add_row.add_child(add_label)
	to.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_row.add_child(to)
	var add: Button = Button.new()
	add.text = "Add"
	add.tooltip_text = "An exit and an entrance in each area, on the sides facing each other on the map"
	add.pressed.connect(func() -> void:
		if to.selected < 0:
			return
		model.checkpoint("Add passage")
		model.add_passage(id, StringName(to.get_item_text(to.selected)))
		_changed())
	add_row.add_child(add)
	_side.add_child(add_row)
	_add_button("+ Door leading nowhere yet", func() -> void:
		model.checkpoint("Add exit")
		model.add_exit(id)
		_changed())

	# Where you arrive when nothing names an entrance (a new game here, an exit with none set)
	var es_all: Array[Entrance] = model.entrances(id)
	if es_all.is_empty():
		var none: Label = Label.new()
		none.text = "No entrances: add one below (an area needs a default start)."
		none.modulate = Color("#ff5a3d")
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_side.add_child(none)
	else:
		var start_pick: OptionButton = OptionButton.new()
		start_pick.clip_text = true
		start_pick.fit_to_longest_item = false
		for e: Entrance in es_all:
			start_pick.add_item(String(e.id))
		start_pick.select(model.default_entrance(id))
		start_pick.tooltip_text = "Where you arrive when nothing names an entrance: a new game here, or an exit with no entrance set"
		start_pick.item_selected.connect(func(k: int) -> void:
			model.checkpoint("Default start")
			model.set_default_entrance(id, k)
			_changed())
		_field("Default start", start_pick)

	# Entrances that aren't a connection's way back (the start, arrivals of one-way exits)
	_heading("Other entrances", ENTRANCE_COLOR)
	var es: Array[Entrance] = model.entrances(id)
	var lone: int = 0
	for i: int in es.size():
		if paired.has(es[i]):
			continue
		lone += 1
		_side.add_child(_entrance_row(id, i, es[i]))
		var from: PackedStringArray = _comes_in(id, es[i], i == 0)
		if not from.is_empty():
			var l: Label = Label.new()
			l.text = "    in from " + ", ".join(from)
			l.modulate = DIM
			_side.add_child(l)
	if lone == 0:
		_note("Every entrance here is part of a connection.")
	_add_button("+ Entrance", func() -> void:
		model.checkpoint("Add entrance")
		model.add_entrance(id)
		_changed())


## One connection: "Door → down" (kind, where it leads, select: Delete on the map removes it), and under it which
## entrance there it arrives at and which way you face there.
func _connection_rows(id: StringName, i: int, x: Exit, back: Entrance) -> void:
	var picked: bool = _map._is_piece(id, "exit", i)
	var box: VBoxContainer = VBoxContainer.new()
	var top: HBoxContainer = HBoxContainer.new()
	var kind: OptionButton = OptionButton.new()
	kind.add_item("Door", 0)
	kind.add_item("Edge", 1)
	kind.select(0 if x.door else 1)
	kind.tooltip_text = "Door: drawn, the prompt over it. Edge: fills the nearest edge (200 deep, 200 from the corners)."
	kind.item_selected.connect(func(k: int) -> void:
		model.checkpoint("Door / edge")
		model.set_door(id, i, k == 0)
		_changed())
	top.add_child(kind)
	var arrow: Label = Label.new()
	arrow.text = "→"
	if picked:  # selected on the map
		arrow.modulate = _map.SELECT
	top.add_child(arrow)
	var room_pick: OptionButton = OptionButton.new()
	room_pick.add_item("(nowhere)")
	var others: Array[StringName] = model.ids()
	for other: StringName in others:
		room_pick.add_item(String(other))
	if x.to != &"" and not model.rooms.has(x.to):  # leads to an area that doesn't exist
		room_pick.add_item("%s (missing)" % x.to)
		room_pick.select(room_pick.item_count - 1)
	else:
		room_pick.select(others.find(x.to) + 1)
	room_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_pick.clip_text = true
	room_pick.fit_to_longest_item = false
	room_pick.custom_minimum_size.x = 60
	room_pick.item_selected.connect(func(k: int) -> void:
		model.checkpoint("Exit target")
		if k == 0 or k > others.size():
			model.set_target(id, i, &"", &"")
		else:
			var target: StringName = others[k - 1]
			var tes: Array[Entrance] = model.entrances(target)
			model.set_target(id, i, target, tes[model.default_entrance(target)].id if not tes.is_empty() else &"")
		_changed())
	top.add_child(room_pick)
	var pick: Button = Button.new()
	pick.text = "◎"
	pick.flat = true
	pick.tooltip_text = "Select it on the map (then Delete removes it, both ways)"
	pick.pressed.connect(func() -> void:
		_map.piece = { "id": id, "kind": "exit", "i": i }
		_map.grab_focus()  # so Delete reaches the map
		_changed())
	top.add_child(pick)
	box.add_child(top)

	var detail: VBoxContainer = VBoxContainer.new()
	var indent: MarginContainer = MarginContainer.new()
	indent.add_theme_constant_override("margin_left", 22)
	indent.add_child(detail)
	box.add_child(indent)
	# Where it arrives there, and which way you face: one line
	var row: HBoxContainer = HBoxContainer.new()
	var at_pick: OptionButton = OptionButton.new()
	at_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	at_pick.clip_text = true
	at_pick.fit_to_longest_item = false
	at_pick.custom_minimum_size.x = 60
	at_pick.tooltip_text = "Where you arrive in %s" % x.to
	var face: OptionButton = OptionButton.new()
	face.add_item("faces →", 0)
	face.add_item("faces ←", 1)
	var tes: Array[Entrance] = model.entrances(x.to) if model.rooms.has(x.to) else ([] as Array[Entrance])
	var arrive: int = -1
	if tes.is_empty():
		at_pick.add_item("(no entrance)" if x.to != &"" else "—")
		at_pick.disabled = true
		face.disabled = true
	else:
		for e: Entrance in tes:
			at_pick.add_item(String(e.id))
		arrive = tes.map(func(e: Entrance) -> StringName: return e.id).find(x.at)
		if arrive < 0:  # none set (or gone): you arrive at that area's default
			arrive = model.default_entrance(x.to)
		at_pick.select(arrive)
		face.select(0 if tes[arrive].face >= 0 else 1)
	at_pick.item_selected.connect(func(k: int) -> void:
		model.checkpoint("Exit target")
		model.set_target(id, i, x.to, StringName(at_pick.get_item_text(k)))
		_changed())
	face.item_selected.connect(func(k: int) -> void:
		model.checkpoint("Entrance facing")
		model.set_face(x.to, arrive, 1 if k == 0 else -1)
		_changed(false))
	row.add_child(at_pick)
	row.add_child(face)
	detail.add_child(row)
	if back == null and x.to != &"":
		var l: Label = Label.new()
		l.text = "one-way: nothing leads back here"
		l.modulate = DIM
		detail.add_child(l)
	if x.door and model.out_of_bounds(id, i):
		var l: Label = Label.new()
		l.text = "the door is outside the area"
		l.modulate = Color("#ff5a3d")
		detail.add_child(l)
	box.add_child(HSeparator.new())
	_side.add_child(box)


## An entrance: its id (rename), facing, remove.
func _entrance_row(id: StringName, i: int, e: Entrance) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var eid: LineEdit = LineEdit.new()
	eid.text = String(e.id)
	eid.add_theme_color_override(&"font_color", ENTRANCE_COLOR if not _map._is_piece(id, "entrance", i) else _map.SELECT)
	eid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	eid.custom_minimum_size.x = 60
	var rename: Callable = func(_t: Variant = null) -> void:
		var t: String = eid.text.strip_edges()
		if t != "" and i < model.entrances(id).size() and StringName(t) != model.entrances(id)[i].id:
			model.checkpoint("Rename entrance")
			model.rename_entrance(id, i, StringName(t))
			_changed()
	eid.text_submitted.connect(rename)
	eid.focus_exited.connect(rename)
	row.add_child(eid)
	var face: OptionButton = OptionButton.new()
	face.add_item("faces →", 0)
	face.add_item("faces ←", 1)
	face.select(0 if e.face >= 0 else 1)
	face.item_selected.connect(func(k: int) -> void:
		model.checkpoint("Entrance facing")
		model.set_face(id, i, 1 if k == 0 else -1)
		_changed(false))
	row.add_child(face)
	row.add_child(_x("Remove this entrance (exits that led here go to the area's default start)", func() -> void:
		model.checkpoint("Remove entrance")
		model.remove_entrance(id, i)
		_changed()))
	return row


## The areas whose exits lead to entrance e here (`first`: it's this area's first entrance, where
## an exit with no entrance set arrives).
func _comes_in(id: StringName, e: Entrance, first: bool) -> PackedStringArray:
	var out: PackedStringArray = []
	for other: StringName in model.ids():
		for x: Exit in model.exits(other):
			if x.to == id and (x.at == e.id or (x.at == &"" and first)) and not out.has(String(other)):
				out.append(String(other))
	return out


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
	var theme: Theme = EditorInterface.get_editor_theme() if Engine.is_editor_hint() else null
	if theme != null and icon != "" and theme.has_icon(icon, &"EditorIcons"):
		b.icon = theme.get_icon(icon, &"EditorIcons")
	b.pressed.connect(fn)
	bar.add_child(b)
	return b


# ---------------- undo ----------------

func _do_undo() -> void:
	var label: String = model.undo()
	_after_history("Undid " + label if label != "" else "Nothing to undo")


func _do_redo() -> void:
	var label: String = model.redo()
	_after_history("Redid " + label if label != "" else "Nothing to redo")


## After an undo or redo the selection may point at things that are gone: keep what still exists.
func _after_history(text: String) -> void:
	if _map.selection != &"" and not model.rooms.has(_map.selection):
		_map.selection = &""
	_map.group = _map.group.filter(func(g: StringName) -> bool: return model.rooms.has(g))
	_map.piece = {}
	_changed()
	_say(text)


## Ctrl/Cmd+Z here undoes the world's edits, not the scene open in the 2D editor (unless a text
## field has the focus: it undoes its own typing).
func _shortcut_input(event: InputEvent) -> void:
	var k: InputEventKey = event as InputEventKey
	if k == null or not k.pressed or not is_visible_in_tree() or model == null:
		return
	var redo: bool = (k.keycode == KEY_Z and k.shift_pressed and k.is_command_or_control_pressed()) or (k.keycode == KEY_Y and k.ctrl_pressed)
	var undo: bool = k.keycode == KEY_Z and not k.shift_pressed and k.is_command_or_control_pressed()
	if not undo and not redo:
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus != null and (not is_ancestor_of(focus) or focus is LineEdit or focus is TextEdit):
		return
	if undo:
		_do_undo()
	else:
		_do_redo()
	get_viewport().set_input_as_handled()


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
