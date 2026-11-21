@tool
extends PanelContainer
## The Workshop tab (WS1, the shell). Three columns:
## - **Library**: a section per kind of content (WorkshopLibrary.KINDS), each collapsible, and a
##   filter. A single click previews an item; a double click (or an edit) pins it.
## - **Workspace**: the open items as tabs (the preview tab's icon is dim) and the active one's
##   workspace (workspace.gd; empty per kind until WS2–WS6).
## - **Inspector**: Godot's own EditorInspector on the item's .tres (WS0), with Save. Rigs are
##   edited in their scene, not here.
## The bar on top launches Live (tools/workshop/live.tscn) and pings it over the debugger.
## Column widths, collapsed sections and open tabs are remembered per project.
## Nothing here touches the game: Live runs as its own process.

const ICONS: Script = preload("res://addons/workshop/icons.gd")
const WORKSPACE: Script = preload("res://addons/workshop/workspace.gd")
## Kinds with their own workspace (the rest get the plain one).
const WORKSPACES: Dictionary = {
	&"weapons": preload("res://addons/workshop/weapon_bench.gd"),
	&"projectiles": preload("res://addons/workshop/projectile_shape.gd"),
	&"effects": preload("res://addons/workshop/effect_lab.gd"),
	&"enemies": preload("res://addons/workshop/enemy_lab.gd"),
	&"rigs": preload("res://addons/workshop/rig_lab.gd"),
}
const LIVE: String = "res://tools/workshop/live.tscn"
const META: String = "workshop"

const ACCENT: Color = Color("#ffd447")  ## the effect yellow
const INK: Color = Color("#0b0a12")
const BG: Color = Color("#15131c")
const PANEL: Color = Color("#1d1a27")
const TEXT: Color = Color("#d8d2e6")
const DIM: Color = Color("#8a829e")

## Live's numbers, four times a second (the bench shows them).
signal stats(data: Dictionary)
## The inspected resource changed (an inspector edit, or a workspace's).
signal edited

var bridge: EditorDebuggerPlugin
## The bench's settings (weapon_bench.gd), remembered per project.
var bench: Dictionary = {}
var _sound: Button
var _mw: Button

var _files: Dictionary = {}  ## kind → paths
var _tabs: Array[Dictionary] = []  ## [{ path, pinned }] (WorkshopLibrary's preview-tab rule)
var _active: int = -1
var _dirty: Dictionary = {}  ## path → true: edited since it was saved
var _collapsed: Dictionary = {}  ## kind → true
var _syncing: bool = false

var _filter: LineEdit
var _sections: VBoxContainer
var _lists: Dictionary = {}  ## kind → ItemList
var _split_lib: HSplitContainer
var _split_insp: HSplitContainer
var _tab_bar: TabBar
var _work: MarginContainer
var _inspector: Control
var _insp_title: Label
var _save: Button
var _dock: Button
var _status: Label
var _ping_at: int = 0
var _live_on: bool = false
var _held: Object  ## what the embedded inspector is editing (see inspect)


func _exit_tree() -> void:
	if _inspector != null:
		_inspector.call(&"edit", null)
	_held = null


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override(&"panel", _flat(BG))
	_collapsed = _recall("collapsed", {})
	bench = _recall("bench", {})
	var root: VBoxContainer = VBoxContainer.new()
	root.add_theme_constant_override(&"separation", 0)
	add_child(root)
	root.add_child(_build_bar())
	_split_lib = HSplitContainer.new()
	_split_lib.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_split_lib)
	_split_lib.add_child(_build_library())
	_split_insp = HSplitContainer.new()
	_split_insp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split_lib.add_child(_split_insp)
	_split_insp.add_child(_build_workspace())
	_split_insp.add_child(_build_inspector())
	_split_lib.split_offset = _recall("lib_offset", 0)
	_split_insp.split_offset = _recall("insp_offset", 0)
	_split_lib.dragged.connect(func(o: int) -> void: _remember("lib_offset", o))
	_split_insp.dragged.connect(func(o: int) -> void: _remember("insp_offset", o))
	if bridge != null:
		bridge.got.connect(_on_got)
		bridge.running_changed.connect(_on_running)
	_reload()
	for t: Variant in _recall("tabs", []):
		if t is Dictionary and FileAccess.file_exists(str(t.get("path", ""))):
			_tabs.append({ "path": str(t.path), "pinned": bool(t.get("pinned", false)) })
	_active = clampi(_recall("active", 0), -1, _tabs.size() - 1)
	_refresh_tabs()
	_show_active()


# ---------------- building ----------------

func _build_bar() -> Control:
	var bar: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = _flat(PANEL)
	sb.set_content_margin_all(6)
	bar.add_theme_stylebox_override(&"panel", sb)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	bar.add_child(row)
	var live: Button = _button(row, "Live", "live", _run_live, "Launch Live (tools/workshop/live.tscn) in the Game view")
	live.icon = ICONS.get_icon("live", INK)
	for s: String in ["normal", "hover", "pressed", "focus"]:
		var st: StyleBoxFlat = _flat(ACCENT if s != "hover" else ACCENT.lightened(0.2), 4)
		st.content_margin_left = 10
		st.content_margin_right = 12
		live.add_theme_stylebox_override(StringName(s), st)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		live.add_theme_color_override(StringName(s), INK)
	_button(row, "", "stop", func() -> void: EditorInterface.stop_playing_scene(), "Stop Live")
	_button(row, "Ping", "ping", _ping, "Ask Live for its frame time")
	_sound = _button(row, "", "sound", _toggle_sound, "Live's sound on or off (remembered)")
	_say_sound()
	_mw = _button(row, "MW", "sounds", _toggle_mw, "")
	_say_mw()
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.modulate = DIM
	row.add_child(_status)
	_button(row, "Rig", "rigs", _new_rig, "Make a new rig (rigs/<name>.tscn) and open it")
	_button(row, "", "reload", _reload, "Read the Library's folders again")
	_say_live()
	return bar


func _build_library() -> Control:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size.x = 220
	col.theme = _theme()
	var pad: MarginContainer = _margin(8)
	col.add_child(pad)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter"
	_filter.right_icon = ICONS.get_icon("search", DIM)
	_filter.clear_button_enabled = true
	_filter.text_changed.connect(func(_t: String) -> void: _fill_library())
	pad.add_child(_filter)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_sections = VBoxContainer.new()
	_sections.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sections.add_theme_constant_override(&"separation", 2)
	scroll.add_child(_sections)
	return col


func _build_workspace() -> Control:
	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.custom_minimum_size.x = 300
	col.theme = _theme()
	col.add_theme_constant_override(&"separation", 0)
	_tab_bar = TabBar.new()
	_tab_bar.tab_close_display_policy = TabBar.CLOSE_BUTTON_SHOW_ALWAYS
	_tab_bar.clip_tabs = true
	_tab_bar.tab_changed.connect(func(i: int) -> void:
		if not _syncing:
			_active = i
			_show_active())
	_tab_bar.tab_close_pressed.connect(_close_tab)
	_tab_bar.gui_input.connect(_on_tab_input)
	col.add_child(_tab_bar)
	_work = _margin(16)
	_work.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_work)
	return col


func _build_inspector() -> Control:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size.x = 320
	var head: HBoxContainer = HBoxContainer.new()
	col.add_child(head)
	_insp_title = Label.new()
	_insp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_insp_title.clip_text = true
	head.add_child(_insp_title)
	_save = _button(head, "Save", "save", _save_active, "Write this .tres")
	_dock = _button(head, "", "open", _open_in_dock, "Open in the main Inspector dock")
	if ClassDB.can_instantiate(&"EditorInspector"):
		_inspector = ClassDB.instantiate(&"EditorInspector")
		_inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
		if _inspector.has_signal(&"property_edited"):
			_inspector.connect(&"property_edited", func(_p: String) -> void: _edited())
		col.add_child(_inspector)
	else:
		var l: Label = Label.new()
		l.text = "No embedded inspector here: use the main dock (the button above)."
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(l)
	return col


# ---------------- the Library ----------------

func _reload() -> void:
	_files = WorkshopLibrary.scan()
	var kept: Array[Dictionary] = []
	for t: Dictionary in _tabs:
		if FileAccess.file_exists(t.path):
			kept.append(t)
	if kept.size() != _tabs.size():
		_tabs = kept
		_active = mini(_active, _tabs.size() - 1)
		_refresh_tabs()
		_show_active()
	_fill_library()


func _fill_library() -> void:
	for c: Node in _sections.get_children():
		c.queue_free()
	_lists.clear()
	var text: String = _filter.text.strip_edges()
	for k: Dictionary in WorkshopLibrary.KINDS:
		var shown: PackedStringArray = []
		for p: String in _files.get(k.id, PackedStringArray()):
			if WorkshopLibrary.matches(p, text):
				shown.append(p)
		if text != "" and shown.is_empty():
			continue
		var open: bool = text != "" or not _collapsed.get(String(k.id), false)
		var head: Button = Button.new()
		head.flat = true
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.text = "%s   %d" % [k.title, shown.size()]
		head.icon = ICONS.get_icon("down" if open else "right", DIM)
		head.add_theme_color_override(&"font_color", TEXT)
		head.tooltip_text = k.dir
		_sections.add_child(head)
		var list: ItemList = ItemList.new()
		list.auto_height = true
		list.visible = open
		list.focus_mode = Control.FOCUS_NONE
		var icon: Texture2D = ICONS.get_icon(String(k.id), DIM)
		for p: String in shown:
			var i: int = list.add_item(WorkshopLibrary.label(p), icon)
			list.set_item_metadata(i, p)
			list.set_item_tooltip(i, p)
		list.item_clicked.connect(func(i: int, _at: Vector2, button: int) -> void:
			if button == MOUSE_BUTTON_LEFT:
				_open(str(list.get_item_metadata(i)), false))
		list.item_activated.connect(func(i: int) -> void: _open(str(list.get_item_metadata(i)), true))
		_sections.add_child(list)
		_lists[k.id] = list
		var id: String = String(k.id)
		head.pressed.connect(func() -> void:
			if _filter.text.strip_edges() != "":
				return
			_collapsed[id] = not _collapsed.get(id, false)
			_remember("collapsed", _collapsed)
			_fill_library())
	_select_in_library()


func _select_in_library() -> void:
	var path: String = _active_path()
	for list: ItemList in _lists.values():
		list.deselect_all()
		for i: int in list.item_count:
			if str(list.get_item_metadata(i)) == path:
				list.select(i)


# ---------------- open items ----------------

func _open(path: String, pin: bool) -> void:
	_active = WorkshopLibrary.open(_tabs, path, pin)
	_refresh_tabs()
	_show_active()


func _close_tab(i: int) -> void:
	_active = WorkshopLibrary.close(_tabs, i, _active)
	_refresh_tabs()
	_show_active()


## A double click on a tab pins it.
func _on_tab_input(e: InputEvent) -> void:
	var mb: InputEventMouseButton = e as InputEventMouseButton
	if mb != null and mb.double_click and mb.button_index == MOUSE_BUTTON_LEFT:
		var i: int = _tab_bar.get_tab_idx_at_point(mb.position)
		if i >= 0:
			_tabs[i].pinned = true
			_refresh_tabs()


func _refresh_tabs() -> void:
	_syncing = true
	_tab_bar.tab_count = _tabs.size()
	for i: int in _tabs.size():
		var t: Dictionary = _tabs[i]
		var p: String = t.path
		_tab_bar.set_tab_title(i, WorkshopLibrary.label(p) + (" *" if _dirty.has(p) else ""))
		_tab_bar.set_tab_icon(i, ICONS.get_icon(String(WorkshopLibrary.kind_of(p)), ACCENT if t.pinned else DIM))
		_tab_bar.set_tab_tooltip(i, p if t.pinned else "%s\n(preview: double-click or edit to keep it open)" % p)
	if _active >= 0:
		_tab_bar.current_tab = _active
	_syncing = false
	var saved: Array = []
	for t: Dictionary in _tabs:
		saved.append(t.duplicate())
	_remember("tabs", saved)
	_remember("active", _active)


func _show_active() -> void:
	for c: Node in _work.get_children():
		c.queue_free()
	var path: String = _active_path()
	if path == "":
		var l: Label = Label.new()
		l.text = "Pick something in the Library. A single click previews it; a double click keeps it open."
		l.modulate = DIM
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_work.add_child(l)
	else:
		var kind: StringName = WorkshopLibrary.kind_of(path)
		if kind == &"weapons":
			bench["a_last"] = path
			save_bench()
		var w: Control = (WORKSPACES.get(kind, WORKSPACE) as Script).new()
		w.set(&"path", path)
		w.set(&"view", self)
		_work.add_child(w)
	var res: Resource = _active_resource()
	inspect(res, path.get_file() if res != null else ("Edited in its scene" if path != "" else ""))
	_select_in_library()
	if bridge != null:
		bridge.call(&"send", "open", [path])


## Put `obj` in the embedded inspector (the active item's resource by default; the bench shows its
## B copy, the effect workspace a layer, the rig workspace a part node or a pose).
func inspect(obj: Object, title: String) -> void:
	if _held is Node and is_instance_valid(_held) and (_held as Node).tree_exiting.is_connected(_on_held_gone):
		(_held as Node).tree_exiting.disconnect(_on_held_gone)
	# EditorInspector keeps a bare pointer to what it edits, not a reference: hold a resource
	# ourselves until the inspector has let go of it, or it's freed under the inspector (a crash).
	# A node can't be held that way: the inspector lets go of it as it leaves the tree.
	if _inspector != null:
		_inspector.call(&"edit", obj)
	_held = obj
	if obj is Node:
		(obj as Node).tree_exiting.connect(_on_held_gone, CONNECT_ONE_SHOT)
	_insp_title.text = title
	_save.disabled = obj == null or not _dirty.has(_file_of(obj))
	_dock.disabled = obj == null


func _on_held_gone() -> void:
	if _inspector != null:
		_inspector.call(&"edit", null)
	_held = null
	_insp_title.text = ""


## The file an inspected thing is saved in (a layer inside an effect: the effect's; a rig's part or
## pose: the rig's scene).
func _file_of(obj: Object) -> String:
	var p: String = (obj as Resource).resource_path.get_slice("::", 0) if obj is Resource else ""
	return p if p != "" else _active_path()


func inspected() -> Object:
	return _held


func _active_path() -> String:
	return str(_tabs[_active].path) if _active >= 0 and _active < _tabs.size() else ""


## The active item's resource (.tres only; rigs are scenes, edited in their scene).
func _active_resource() -> Resource:
	var path: String = _active_path()
	if path.get_extension() != "tres" or not ResourceLoader.exists(path):
		return null
	return load(path)


func _open_in_dock() -> void:
	if _held is Resource:
		EditorInterface.edit_resource(_held)
	elif _held is Node:
		EditorInterface.inspect_object(_held)


## Something changed the inspected thing (the inspector, or a workspace): pin its tab, mark it.
func mark_edited() -> void:
	_edited()


func _edited() -> void:
	var path: String = _active_path()
	if path == "":
		return
	WorkshopLibrary.pin(_tabs, path)
	_dirty[_file_of(_held) if _held != null else path] = true
	_save.disabled = false
	_refresh_tabs()
	edited.emit()


func _save_active() -> void:
	var path: String = _active_path()
	if path.get_extension() == "tscn":  # a rig: the workspace saves the scene open in the editor
		var w: Node = _work.get_child(-1) if _work.get_child_count() > 0 else null
		if w != null and w.has_method(&"save"):
			if w.call(&"save"):
				_dirty.erase(path)
				_save.disabled = true
				_refresh_tabs()
		return
	if _held == null or not _held is Resource:
		return
	var file: String = _file_of(_held)
	var res: Resource = _held if (_held as Resource).resource_path == file else load(file)  # a layer: save its effect
	var err: Error = ResourceSaver.save(res, file)
	if err != OK:
		_status.text = "Couldn't save %s (error %d)" % [file, err]
		return
	_dirty.erase(file)
	_save.disabled = true
	_refresh_tabs()


func is_dirty(path: String) -> bool:
	return _dirty.has(path)


func forget_dirty(path: String) -> void:
	_dirty.erase(path)
	_refresh_tabs()


# ---------------- a new rig ----------------

func _new_rig() -> void:
	var d: ConfirmationDialog = ConfirmationDialog.new()
	d.title = "New rig"
	var name_edit: LineEdit = LineEdit.new()
	name_edit.placeholder_text = "Name (e.g. Tiny bot)"
	d.add_child(name_edit)
	d.register_text_enter(name_edit)
	d.confirmed.connect(func() -> void:
		var path: String = RigEdit.new_rig_path(name_edit.text)
		if path == "" or FileAccess.file_exists(path):
			_status.text = "Can't make that rig: %s" % ("a name is needed" if path == "" else path + " is taken")
		else:
			var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			f.store_string(RigEdit.new_rig_text(name_edit.text))
			f.close()
			EditorInterface.get_resource_filesystem().update_file(path)
			_reload()
			_open(path, true)
		d.queue_free())
	d.canceled.connect(d.queue_free)
	add_child(d)
	d.popup_centered(Vector2i(320, 100))
	name_edit.grab_focus()


# ---------------- Live ----------------

func launch_live() -> void:
	EditorInterface.play_custom_scene(LIVE)
	_status.text = "Live: starting…"


func _run_live() -> void:
	launch_live()


func live_on() -> bool:
	return _live_on


func _ping() -> void:
	_ping_at = Time.get_ticks_usec()
	if bridge == null or not bridge.call(&"send", "ping", [_ping_at]):
		_status.text = "Live isn't running"


func _toggle_sound() -> void:
	_remember("muted", not bool(_recall("muted", false)))
	_say_sound()
	send("mute", [bool(_recall("muted", false))])


func _say_sound() -> void:
	var off: bool = bool(_recall("muted", false))
	_sound.icon = ICONS.get_icon("muted" if off else "sound")
	_sound.tooltip_text = "Live is muted (click for sound)" if off else "Live plays sound (click to mute)"


func _toggle_mw() -> void:
	_remember("music_weapons", not bool(_recall("music_weapons", true)))
	_say_mw()
	send("music_weapons", [bool(_recall("music_weapons", true))])


func _say_mw() -> void:
	var on: bool = bool(_recall("music_weapons", true))
	_mw.text = "MW on" if on else "MW off"
	_mw.tooltip_text = ("Live plays the music-based weapon sounds (click for the old ones)" if on
		else "Live plays each weapon's own sounds (click for the music-based ones)")


## Send Live a message (false when it isn't running).
func send(message: String, data: Array = []) -> bool:
	return bridge != null and bool(bridge.call(&"send", message, data))


func save_bench() -> void:
	_remember("bench", bench)


## The weapon on the bench: the open one, else the last one opened.
func bench_weapon() -> String:
	var path: String = _active_path()
	return path if WorkshopLibrary.kind_of(path) == &"weapons" else str(bench.get("a_last", ""))


## Live's whole setup from the bench settings (see tools/workshop/live.gd).
func send_setup() -> void:
	var c: Dictionary = bench.duplicate(true)
	c.erase("a_last")
	c.erase("b_mode")
	var a: String = bench_weapon()
	c["a"] = a
	var mode: String = str(bench.get("b_mode", "copy"))
	c["b"] = WorkshopLibrary.b_path(a) if mode == "copy" and a != "" else (mode if mode != "copy" else "")
	send("setup", [c])


func _on_running(on: bool) -> void:
	_live_on = on
	_say_live()


func _on_got(message: String, data: Array) -> void:
	match message:
		"hello":
			_live_on = true
			_ping()
			send("open", [_active_path()])
			send_setup()
			send("mute", [bool(_recall("muted", false))])
			send("music_weapons", [bool(_recall("music_weapons", true))])
		"pong":
			var rtt: float = (Time.get_ticks_usec() - int(data[0])) / 1000.0
			_status.text = "Live: on   ping %.1f ms   %.2f ms a frame   %d fps" % [rtt, float(data[1]), int(data[2])]
		"stats":
			if not data.is_empty() and data[0] is Dictionary:
				stats.emit(data[0])


func _say_live() -> void:
	if _status != null:
		_status.text = "Live: on" if _live_on else "Live: off"


# ---------------- look ----------------

func _theme() -> Theme:
	var t: Theme = Theme.new()
	t.set_stylebox(&"panel", &"ItemList", StyleBoxEmpty.new())
	t.set_stylebox(&"focus", &"ItemList", StyleBoxEmpty.new())
	var sel: StyleBoxFlat = _flat(Color(ACCENT, 0.14))
	sel.border_width_left = 2
	sel.border_color = ACCENT
	t.set_stylebox(&"selected", &"ItemList", sel)
	t.set_stylebox(&"selected_focus", &"ItemList", sel)
	t.set_stylebox(&"hovered", &"ItemList", _flat(Color(TEXT, 0.06)))
	t.set_color(&"font_color", &"ItemList", TEXT)
	t.set_color(&"font_selected_color", &"ItemList", ACCENT)
	t.set_color(&"font_hovered_color", &"ItemList", Color.WHITE)
	t.set_constant(&"v_separation", &"ItemList", 2)
	t.set_constant(&"icon_margin", &"ItemList", 6)
	var tab: StyleBoxFlat = _flat(BG)
	tab.border_width_bottom = 2
	tab.border_color = ACCENT
	tab.set_content_margin_all(6)
	t.set_stylebox(&"tab_selected", &"TabBar", tab)
	var off: StyleBoxFlat = _flat(PANEL)
	off.set_content_margin_all(6)
	t.set_stylebox(&"tab_unselected", &"TabBar", off)
	t.set_stylebox(&"tab_hovered", &"TabBar", off)
	t.set_color(&"font_selected_color", &"TabBar", TEXT)
	t.set_color(&"font_unselected_color", &"TabBar", DIM)
	return t


static func _flat(c: Color, radius: int = 0) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(radius)
	return s


func _margin(m: int) -> MarginContainer:
	var box: MarginContainer = MarginContainer.new()
	for s: String in ["left", "right", "top", "bottom"]:
		box.add_theme_constant_override("margin_" + s, m)
	return box


func _button(parent: Control, text: String, icon: String, f: Callable, tip: String = "") -> Button:
	var b: Button = Button.new()
	b.text = text
	b.icon = ICONS.get_icon(icon)
	b.tooltip_text = tip
	b.pressed.connect(f)
	parent.add_child(b)
	return b


# ---------------- remembered per project ----------------

func _recall(key: String, default: Variant) -> Variant:
	return EditorInterface.get_editor_settings().get_project_metadata(META, key, default)


func _remember(key: String, value: Variant) -> void:
	EditorInterface.get_editor_settings().set_project_metadata(META, key, value)
