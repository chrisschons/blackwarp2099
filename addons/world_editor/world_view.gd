@tool
extends VBoxContainer
## The World tab: every room as a node (its box on the map is its size, as in the JS world map),
## its entrances as ports on the left and its exits as ports on the right. A wire from an exit to
## an entrance is where that exit leads.
##   drag a room          move it on the map
##   drag exit → entrance  lead the exit there; drag a wire off its entrance to cut it
##   select two, Passage  a two-way passage: an exit and an entrance in each, on facing sides
##   + exit / + entrance  on a room's title bar; × on a row removes it
##   double-click a room  open its scene
##   New room             from rooms/room_template.tscn, with the id typed beside it
##   Save                 writes the changed rooms and content/world.tres (rooms open in the
##                        editor are skipped: close them and Save again)

const INK: Color = Color("#0b0a12")
const ENTRANCE_COLOR: Color = Color("#35e0c0")
const EXIT_COLOR: Color = Color("#ff3f7f")
const DOOR_COLOR: Color = Color("#ece4d0")

var model: WorldModel
var _graph: GraphEdit
var _status: Label
var _new_id: LineEdit
var _save: Button


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var bar: HBoxContainer = HBoxContainer.new()
	add_child(bar)
	_new_id = LineEdit.new()
	_new_id.placeholder_text = "new-room-id"
	_new_id.custom_minimum_size.x = 180
	bar.add_child(_new_id)
	_button(bar, "New room", "Add", _new_room, "A new room from rooms/room_template.tscn, in the middle of the view")
	_button(bar, "Passage", "GraphEdit", _passage, "Select two rooms: a two-way passage between them")
	bar.add_child(VSeparator.new())
	_save = _button(bar, "Save", "Save", _do_save, "Write the changed rooms and content/world.tres")
	_button(bar, "Reload", "Reload", _reload, "Drop unsaved changes and read everything again")
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	bar.add_child(_status)

	_graph = GraphEdit.new()
	_graph.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph.right_disconnects = true
	_graph.show_arrange_button = false
	_graph.minimap_enabled = true
	_graph.zoom_min = 0.1
	_graph.zoom = 0.6
	add_child(_graph)
	_graph.connection_request.connect(_on_connect)
	_graph.disconnection_request.connect(_on_disconnect)
	_graph.end_node_move.connect(_on_moved)
	_reload()


func _button(bar: HBoxContainer, text: String, icon: String, fn: Callable, tip: String) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.flat = true
	if Engine.is_editor_hint() and EditorInterface.get_editor_theme() != null:
		b.icon = EditorInterface.get_editor_theme().get_icon(icon, &"EditorIcons")
	b.pressed.connect(fn)
	bar.add_child(b)
	return b


func _reload() -> void:
	if model != null:
		model.free_rooms()
	model = WorldModel.new()
	model.load_all()
	_rebuild()
	_say("%d rooms, %d exits" % [model.ids().size(), model.links().size()])


func _exit_tree() -> void:
	if model != null:
		model.free_rooms()


# ---------------- the graph ----------------

## Builds every room node and wire again from the model (keeping the view where it was).
func _rebuild() -> void:
	var keep_scroll: Vector2 = _graph.scroll_offset
	_graph.clear_connections()
	for c: Node in _graph.get_children():
		if c is GraphNode:
			_graph.remove_child(c)
			c.queue_free()
	for id: StringName in model.ids():
		_graph.add_child(_room_node(id))
	for id: StringName in model.ids():
		for i: int in model.exits(id).size():
			var t: Array = model.target(id, i)
			if not t.is_empty():
				_graph.connect_node(String(id), i, String(t[0]), t[1])
	_graph.scroll_offset = keep_scroll
	_save.text = "Save*" if not model.dirty.is_empty() or model.world_dirty else "Save"


func _room_node(id: StringName) -> GraphNode:
	var r: Room = model.room(id)
	var g: GraphNode = GraphNode.new()
	g.name = String(id)
	g.title = String(id) + ("  •" if model.dirty.has(id) else "")
	g.tooltip_text = "%s\n%d × %d, view %d\nDouble-click to open the scene" % [r.title, r.size.x, r.size.y, r.view]
	g.position_offset = model.world.positions.get(id, Vector2.ZERO)
	g.custom_minimum_size = (r.size * WorldModel.K).max(Vector2(180, 60))
	g.resizable = false
	g.gui_input.connect(func(e: InputEvent) -> void:
		var mb: InputEventMouseButton = e as InputEventMouseButton
		if mb != null and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
			_open(id))
	var tb: HBoxContainer = g.get_titlebar_hbox()
	tb.add_child(_mini("+exit", "Add a door in the middle (leading nowhere yet)", func() -> void:
		model.add_exit(id)
		_changed()))
	tb.add_child(_mini("+entrance", "Add an entrance in the middle", func() -> void:
		model.add_entrance(id)
		_changed()))

	var es: Array[Entrance] = model.entrances(id)
	var xs: Array[Exit] = model.exits(id)
	var rows: int = maxi(1, maxi(es.size(), xs.size()))
	for i: int in rows:
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		if i < es.size():
			var ei: int = i
			row.add_child(_mini("×", "Remove this entrance", func() -> void:
				model.remove_entrance(id, ei)
				_changed()))
			var el: Label = Label.new()
			el.text = String(es[i].id)
			el.modulate = ENTRANCE_COLOR
			row.add_child(el)
		var gap: Control = Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gap)
		if i < xs.size():
			var x: Exit = xs[i]
			var xl: Label = Label.new()
			xl.text = ("door → " if x.door else "edge → ") + (String(x.to) if x.to != &"" else "(nowhere)")
			xl.modulate = DOOR_COLOR if x.door else EXIT_COLOR
			if x.to != &"" and not model.rooms.has(x.to):
				xl.modulate = Color.ORANGE_RED
				xl.tooltip_text = "No room called %s" % x.to
			xl.mouse_filter = Control.MOUSE_FILTER_PASS
			row.add_child(xl)
			var xi: int = i
			row.add_child(_mini("×", "Remove this exit", func() -> void:
				model.remove_exit(id, xi)
				_changed()))
		g.add_child(row)
		g.set_slot(i, i < es.size(), 0, ENTRANCE_COLOR, i < xs.size(), 0,
			(DOOR_COLOR if xs[i].door else EXIT_COLOR) if i < xs.size() else EXIT_COLOR)
	return g


func _mini(text: String, tip: String, fn: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.tooltip_text = tip
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(fn)
	return b


func _changed() -> void:
	_rebuild()
	var n: int = model.dirty.size()
	_say("%d room%s changed: Save writes them" % [n, "" if n == 1 else "s"] if n > 0 else "")


func _say(text: String) -> void:
	_status.text = "  " + text


# ---------------- what the graph asks for ----------------

func _on_connect(from_node: StringName, from_port: int, to_node: StringName, to_port: int) -> void:
	model.link(from_node, from_port, to_node, to_port)
	_changed()


func _on_disconnect(from_node: StringName, from_port: int, _to_node: StringName, _to_port: int) -> void:
	model.unlink(from_node, from_port)
	_changed()


func _on_moved() -> void:
	for c: Node in _graph.get_children():
		var g: GraphNode = c as GraphNode
		if g != null and g.selected:
			model.move(StringName(g.name), g.position_offset)
	_save.text = "Save*"


func _selected() -> Array[StringName]:
	var out: Array[StringName] = []
	for c: Node in _graph.get_children():
		var g: GraphNode = c as GraphNode
		if g != null and g.selected:
			out.append(StringName(g.name))
	return out


func _passage() -> void:
	var sel: Array[StringName] = _selected()
	if sel.size() != 2:
		_say("Passage: select exactly two rooms (Ctrl/Cmd-click the second)")
		return
	model.add_passage(sel[0], sel[1])
	_changed()


func _new_room() -> void:
	var id: String = _new_id.text.strip_edges()
	if not WorldModel.valid_id(id):
		_say("New room: type an id first: lower case, words joined by -  (e.g. upper-mines)")
		return
	if model.rooms.has(StringName(id)) or ResourceLoader.exists(model.scene_path(StringName(id))):
		_say("New room: %s already exists" % id)
		return
	var middle: Vector2 = (_graph.scroll_offset + _graph.size / 2.0) / _graph.zoom
	model.new_room(StringName(id), middle - Vector2(120, 60))
	_new_id.text = ""
	_changed()


func _do_save() -> void:
	var open: Array[String] = []
	if Engine.is_editor_hint():
		open.assign(EditorInterface.get_open_scenes())
	var skipped: Array[StringName] = model.save(open)
	if Engine.is_editor_hint():
		EditorInterface.get_resource_filesystem().scan()
	_rebuild()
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
