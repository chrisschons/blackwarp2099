@tool
extends PanelContainer
## The Workshop tab (WS1, the shell; WS-R1, Godot's three columns). Three columns, each divider a
## 1 px line (BORDER) that still drags to resize:
## - **Library**: a section per kind of content (WorkshopLibrary.KINDS), each collapsible, and a
##   filter. A single click previews an item; a double click (or an edit) pins it. Rigs has a +.
## - **Work area**: the open items as tabs (the preview tab's icon is dim), then the active kind's
##   own toolbar, then its workspace (workspace.gd and the ones in WORKSPACES). Nothing open: an
##   empty state, no toolbar. Kinds that use Demo (DEMO_KINDS) get a status dot in the toolbar:
##   grey Demo isn't running, yellow connecting (running, not answering yet), green answering.
## - **Inspector**: Godot's own EditorInspector on the item's .tres (WS0), with Save. Rigs are
##   edited in their scene, not here.
## Column widths, collapsed sections, open tabs and the bench settings are remembered per project.
## Nothing here touches the game: Demo runs as its own process.

const ICONS: Script = preload("res://addons/workshop/icons.gd")
const WORKSPACE: Script = preload("res://addons/workshop/workspace.gd")
## Kinds with their own workspace (the rest get the plain one).
const WORKSPACES: Dictionary = {
	&"weapons": preload("res://addons/workshop/weapon_bench.gd"),
	&"projectiles": preload("res://addons/workshop/projectile_shape.gd"),
	&"effects": preload("res://addons/workshop/effect_lab.gd"),
	&"enemies": preload("res://addons/workshop/enemy_lab.gd"),
	&"rigs": preload("res://addons/workshop/rig_lab.gd"),
	&"light": preload("res://addons/workshop/light_bench.gd"),
	&"weather": preload("res://addons/workshop/rain_bench.gd"),
	&"falls": preload("res://addons/workshop/fall_bench.gd"),
	&"tears": preload("res://addons/workshop/tear_bench.gd"),
	&"clouds": preload("res://addons/workshop/sky_bench.gd"),
	&"sky": preload("res://addons/workshop/sky_bench.gd"),
	&"water": preload("res://addons/workshop/water_bench.gd"),
	&"music": preload("res://addons/workshop/audio_bench.gd"),
	&"sounds": preload("res://addons/workshop/audio_bench.gd"),
}
## Kinds whose workspace drives Demo (the toolbar's Demo button and status dot).
const DEMO_KINDS: Array[StringName] = [&"weapons", &"enemies", &"effects"]
## Kinds whose toolbar also has Surge, Pause, Step and Reset view.
const SIM_KINDS: Array[StringName] = [&"weapons", &"enemies"]
const DEMO: String = "res://tools/workshop/demo.tscn"
const META: String = "workshop"
const PING_EVERY: float = 1.0
const ANSWER_MS: int = 2500  ## a pong this recent: Demo is answering

const ACCENT: Color = Color("#ffd447")  ## the effect yellow
const INK: Color = Color("#0b0a12")
const BG: Color = Color("#15131c")
const PANEL: Color = Color("#1d1a27")
const BORDER: Color = Color("#363044")  ## the column dividers and the toolbar's underline
const TEXT: Color = Color("#d8d2e6")
const DIM: Color = Color("#8a829e")
const DOT_OFF: Color = Color("#6b6578")
const DOT_WAIT: Color = Color("#ffd447")
const DOT_ON: Color = Color("#4fd27a")

## Demo's numbers, four times a second (the bench shows them).
signal stats(data: Dictionary)
## The inspected resource changed (an inspector edit, or a workspace's).
signal edited

var bridge: EditorDebuggerPlugin
## The bench's settings (weapon_bench.gd, enemy_lab.gd, effect_lab.gd), remembered per project.
var bench: Dictionary = {}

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
var _toolbar: PanelContainer
var _tools: HBoxContainer  ## the active kind's actions (rebuilt with each workspace)
var _work: MarginContainer
var _inspector: Control
var _insp_title: Label
var _save: Button
var _dock: Button
var _status: Label
var _dot: Control
var _dot_color: Color = DOT_OFF
var _ping_timer: Timer
var _ping_at: int = 0
var _pong_at: int = -1  ## ticks (ms) of the last pong; -1 none since Demo started
var _ping_info: String = ""
var _demo_on: bool = false
var _held: Object  ## what the embedded inspector is editing (see inspect)
# The toolbar's Demo widgets (only while a Demo kind is open).
var _demo_btn: Button
var _surge_box: CheckBox
var _pause_btn: Button
var _sound: Button
var _mw: Button


func _exit_tree() -> void:
	if _inspector != null:
		_inspector.call(&"edit", null)
	_held = null


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_stylebox_override(&"panel", _flat(BG))
	_collapsed = _recall("collapsed", {})
	bench = _recall("bench", {})
	_forget_ab()
	_split_lib = HSplitContainer.new()
	_split_lib.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_split_lib)
	_split_lib.add_child(_column(_build_library(), false))
	_split_insp = HSplitContainer.new()
	_split_insp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_split_lib.add_child(_split_insp)
	_split_insp.add_child(_build_workspace())
	_split_insp.add_child(_column(_build_inspector(), true))
	_split_lib.split_offset = _recall("lib_offset", 0)
	_split_insp.split_offset = _recall("insp_offset", 0)
	_split_lib.dragged.connect(func(o: int) -> void: _remember("lib_offset", o))
	_split_insp.dragged.connect(func(o: int) -> void: _remember("insp_offset", o))
	_ping_timer = Timer.new()
	_ping_timer.wait_time = PING_EVERY
	_ping_timer.timeout.connect(_on_ping_timer)
	add_child(_ping_timer)
	_ping_timer.start()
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


## Settings left from the A/B bench (removed in WS-R1).
func _forget_ab() -> void:
	if bench.has("a_last") and not bench.has("last_weapon"):
		bench["last_weapon"] = bench["a_last"]
	for k: String in ["a_last", "ab", "b_mode", "b"]:
		bench.erase(k)


# ---------------- building ----------------

## A column with its 1 px divider on the side that faces the work area.
func _column(content: Control, divider_left: bool) -> PanelContainer:
	var box: PanelContainer = PanelContainer.new()
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = BORDER
	if divider_left:
		sb.border_width_left = 1
		sb.content_margin_left = 1
	else:
		sb.border_width_right = 1
		sb.content_margin_right = 1
	box.add_theme_stylebox_override(&"panel", sb)
	box.size_flags_horizontal = content.size_flags_horizontal
	box.add_child(content)
	return box


func _build_library() -> Control:
	var col: VBoxContainer = VBoxContainer.new()
	col.custom_minimum_size.x = 220
	col.theme = _theme()
	var pad: MarginContainer = _margin(8)
	col.add_child(pad)
	var head: HBoxContainer = HBoxContainer.new()
	pad.add_child(head)
	_filter = LineEdit.new()
	_filter.placeholder_text = "Filter"
	_filter.right_icon = ICONS.get_icon("search", DIM)
	_filter.clear_button_enabled = true
	_filter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter.text_changed.connect(func(_t: String) -> void: _fill_library())
	head.add_child(_filter)
	var again: Button = _button(head, "", "reload", _reload, "Read the Library's folders again")
	again.flat = true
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
	col.add_child(_build_toolbar())
	# Own scroll, so a tall bench can't grow the whole tab (that clipped all three columns).
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_work = _margin(16)
	_work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_work.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(_work)
	return col


## The work area's toolbar: the kind's actions (_tools), a status line, Demo's dot.
func _build_toolbar() -> Control:
	_toolbar = PanelContainer.new()
	var sb: StyleBoxFlat = _flat(PANEL)
	sb.set_content_margin_all(6)
	sb.border_width_bottom = 1
	sb.border_color = BORDER
	_toolbar.add_theme_stylebox_override(&"panel", sb)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	_toolbar.add_child(row)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override(&"separation", 6)
	row.add_child(_tools)
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	_status.modulate = DIM
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_status)
	_dot = Control.new()
	_dot.custom_minimum_size = Vector2(14, 14)
	_dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_dot.mouse_filter = Control.MOUSE_FILTER_PASS
	_dot.draw.connect(func() -> void: _dot.draw_circle(_dot.size / 2.0, 5.0, _dot_color))
	row.add_child(_dot)
	return _toolbar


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


# ---------------- the toolbar ----------------

## The active kind's toolbar: Demo's controls for the kinds that use it, New rig for rigs, then
## whatever the workspace adds (its fill_toolbar).
func _fill_toolbar(kind: StringName, w: Node) -> void:
	for c: Node in _tools.get_children():
		_tools.remove_child(c)
		c.queue_free()
	_demo_btn = null
	_surge_box = null
	_pause_btn = null
	_sound = null
	_mw = null
	if kind in DEMO_KINDS:
		_demo_btn = _button(_tools, "Demo", "demo", _toggle_demo, "")
		_say_demo_button()
	if kind in SIM_KINDS:
		_surge_box = CheckBox.new()
		_surge_box.text = "Surge"
		_surge_box.tooltip_text = "Surge in Demo: on for as long as this is checked"
		_surge_box.button_pressed = bool(bench.get("surge", false))
		_surge_box.toggled.connect(func(on: bool) -> void:
			bench["surge"] = on
			save_bench()
			send("surge", [on]))
		_tools.add_child(_surge_box)
		_pause_btn = _button(_tools, "Pause", "pause", func() -> void: pass, "Freeze Demo (P in Demo). The view and dragging still work.")
		_pause_btn.toggle_mode = true
		_pause_btn.button_pressed = bool(bench.get("paused", false))
		_pause_btn.toggled.connect(func(on: bool) -> void:
			bench["paused"] = on
			save_bench()
			send("pause", [on]))
		_button(_tools, "", "step", func() -> void: send("step"), "One frame forward while paused (. in Demo)")
		_button(_tools, "Reset view", "fit", func() -> void: send("fit"), "Fit Demo's view to its walls (0 in Demo)")
		_sound = _button(_tools, "", "sound", _toggle_sound, "")
		_say_sound()
		_mw = _button(_tools, "MW", "sounds", _toggle_mw, "")
		_say_mw()
	if kind == &"rigs":
		_button(_tools, "New rig", "plus", _new_rig, "Make a new rig (rigs/<name>.tscn) and open it")
	if w != null and w.has_method(&"fill_toolbar"):
		w.call(&"fill_toolbar", _tools)
	_dot.visible = kind in DEMO_KINDS
	_say_dot()


func _toggle_demo() -> void:
	if _demo_on:
		EditorInterface.stop_playing_scene()
	else:
		launch_demo()


func _say_demo_button() -> void:
	if not is_instance_valid(_demo_btn):
		return
	_demo_btn.text = "Stop" if _demo_on else "Demo"
	_demo_btn.icon = ICONS.get_icon("stop" if _demo_on else "demo", INK)
	_demo_btn.tooltip_text = "Stop the running scene" if _demo_on else "Launch Demo (tools/workshop/demo.tscn) in the Game view"
	for s: String in ["normal", "hover", "pressed", "focus"]:
		var st: StyleBoxFlat = _flat(ACCENT if s != "hover" else ACCENT.lightened(0.2), 4)
		st.content_margin_left = 10
		st.content_margin_right = 12
		_demo_btn.add_theme_stylebox_override(StringName(s), st)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_demo_btn.add_theme_color_override(StringName(s), INK)


## Grey: not running. Yellow: running, no answer yet (or lately). Green: answering pings.
func _say_dot() -> void:
	var answering: bool = _demo_on and _pong_at >= 0 and Time.get_ticks_msec() - _pong_at < ANSWER_MS
	_dot_color = DOT_ON if answering else (DOT_WAIT if _demo_on else DOT_OFF)
	_dot.tooltip_text = ("Demo: answering   " + _ping_info) if answering else (
		"Demo: connecting…" if _demo_on else "Demo isn't running")
	_dot.queue_redraw()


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
	for k: Dictionary in WorkshopLibrary.sections(_files, func(p: String) -> bool: return WorkshopLibrary.is_special(p)):
		var shown: PackedStringArray = []
		for p: String in k.paths:
			if WorkshopLibrary.matches(p, text):
				shown.append(p)
		if text != "" and shown.is_empty():
			continue
		var open: bool = text != "" or not _collapsed.get(k.id, false)
		var head_row: HBoxContainer = HBoxContainer.new()
		_sections.add_child(head_row)
		var head: Button = Button.new()
		head.flat = true
		head.alignment = HORIZONTAL_ALIGNMENT_LEFT
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.text = "%s   %d" % [k.title, shown.size()]
		head.icon = ICONS.get_icon("down" if open else "right", DIM)
		head.add_theme_color_override(&"font_color", TEXT)
		head.tooltip_text = k.dir
		head_row.add_child(head)
		if k.kind == &"rigs":
			var add: Button = _button(head_row, "", "plus", _new_rig, "Make a new rig (rigs/<name>.tscn) and open it")
			add.flat = true
		var list: ItemList = ItemList.new()
		list.auto_height = true
		list.visible = open
		list.focus_mode = Control.FOCUS_NONE
		var icon: Texture2D = ICONS.get_icon(String(k.kind), DIM)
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
		var id: String = k.id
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
	_tab_bar.visible = not _tabs.is_empty()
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
	var w: Control = null
	if path == "":
		_toolbar.visible = false
		var l: Label = Label.new()
		l.text = "Nothing open.\nPick something in the Library: a single click previews it, a double click keeps it open."
		l.modulate = DIM
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_work.add_child(l)
	else:
		var kind: StringName = WorkshopLibrary.kind_of(path)
		if kind == &"weapons":
			bench["last_weapon"] = path
			save_bench()
		w = (WORKSPACES.get(kind, WORKSPACE) as Script).new()
		w.set(&"path", path)
		w.set(&"view", self)
		_work.add_child(w)
		_toolbar.visible = true
		_status.text = ""
		_fill_toolbar(kind, w)
	var res: Resource = _active_resource()
	inspect(res, path.get_file() if res != null else ("Edited in its scene" if path != "" else ""))
	_select_in_library()
	if bridge != null:
		bridge.call(&"send", "open", [path])


## Put `obj` in the embedded inspector (the active item's resource by default; the effect
## workspace shows a layer, the rig workspace a part node or a pose).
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
	if file.get_extension() == "tscn" and (_held as Resource).resource_path != file:
		say("This is part of %s: save that scene in the editor (Cmd+S)" % file.get_file())
		return
	var res: Resource = _held if (_held as Resource).resource_path == file else load(file)  # a layer: save its effect
	var err: Error = ResourceSaver.save(res, file)
	if err != OK:
		say("Couldn't save %s (error %d)" % [file, err])
		return
	_dirty.erase(file)
	_save.disabled = true
	_refresh_tabs()


func is_dirty(path: String) -> bool:
	return _dirty.has(path)


func forget_dirty(path: String) -> void:
	_dirty.erase(path)
	_refresh_tabs()


## A line in the toolbar's status (and the output, for when nothing is open).
func say(text: String) -> void:
	_status.text = text
	if not _toolbar.visible:
		print("Workshop: ", text)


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
			say("Can't make that rig: %s" % ("a name is needed" if path == "" else path + " is taken"))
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


# ---------------- Demo ----------------

func launch_demo() -> void:
	EditorInterface.play_custom_scene(DEMO)
	_pong_at = -1
	say("Demo: starting…")


func demo_on() -> bool:
	return _demo_on


func _on_ping_timer() -> void:
	if _demo_on:
		_ping_at = Time.get_ticks_usec()
		send("ping", [_ping_at])
	if is_instance_valid(_dot) and _dot.is_visible_in_tree():
		_say_dot()


func _toggle_sound() -> void:
	_remember("muted", not bool(_recall("muted", false)))
	_say_sound()
	send("mute", [bool(_recall("muted", false))])


func _say_sound() -> void:
	if not is_instance_valid(_sound):
		return
	var off: bool = bool(_recall("muted", false))
	_sound.icon = ICONS.get_icon("muted" if off else "sound")
	_sound.tooltip_text = "Demo is muted (click for sound)" if off else "Demo plays sound (click to mute)"


func _toggle_mw() -> void:
	_remember("music_weapons", not bool(_recall("music_weapons", true)))
	_say_mw()
	send("music_weapons", [bool(_recall("music_weapons", true))])


func _say_mw() -> void:
	if not is_instance_valid(_mw):
		return
	var on: bool = bool(_recall("music_weapons", true))
	_mw.text = "MW on" if on else "MW off"
	_mw.tooltip_text = ("Demo plays the music-based weapon sounds (click for the old ones)" if on
		else "Demo plays each weapon's own sounds (click for the music-based ones)")


## Send Demo a message (false when it isn't running).
func send(message: String, data: Array = []) -> bool:
	return bridge != null and bool(bridge.call(&"send", message, data))


func save_bench() -> void:
	_remember("bench", bench)


## The weapon on the bench: the open one, else the last one opened.
func bench_weapon() -> String:
	var path: String = _active_path()
	return path if WorkshopLibrary.kind_of(path) == &"weapons" else str(bench.get("last_weapon", ""))


## Demo's whole setup from the bench settings (see tools/workshop/demo.gd).
func send_setup() -> void:
	var c: Dictionary = bench.duplicate(true)
	for k: String in ["last_weapon", "fx", "fold_loadout"]:
		c.erase(k)
	c["weapon"] = bench_weapon()
	send("setup", [c])


func _on_running(on: bool) -> void:
	_demo_on = on
	if not on:  # a new Demo starts running (Surge is kept: it's the Workshop's to say)
		_pong_at = -1
		say("")
		bench["paused"] = false
		save_bench()
		if is_instance_valid(_pause_btn):
			_pause_btn.set_pressed_no_signal(false)
	_say_demo_button()
	_say_dot()


func _on_got(message: String, data: Array) -> void:
	match message:
		"hello":
			_demo_on = true
			_pong_at = Time.get_ticks_msec()
			say("")
			send("open", [_active_path()])
			send_setup()
			send("mute", [bool(_recall("muted", false))])
			send("music_weapons", [bool(_recall("music_weapons", true))])
			_say_demo_button()
			_say_dot()
		"pong":
			_pong_at = Time.get_ticks_msec()
			var rtt: float = (Time.get_ticks_usec() - int(data[0])) / 1000.0
			_ping_info = "ping %.1f ms   %.2f ms a frame   %d fps" % [rtt, float(data[1]), int(data[2])]
			_say_dot()
		"state":
			if not data.is_empty() and data[0] is Dictionary:
				_on_state(data[0])
		"stats":
			if not data.is_empty() and data[0] is Dictionary:
				stats.emit(data[0])


## Demo's pause and Surge (it may have changed them itself: P in Demo).
func _on_state(s: Dictionary) -> void:
	bench["paused"] = bool(s.get("paused", false))
	bench["surge"] = bool(s.get("surge", false))
	save_bench()
	if is_instance_valid(_pause_btn):
		_pause_btn.set_pressed_no_signal(bench.paused)
	if is_instance_valid(_surge_box):
		_surge_box.set_pressed_no_signal(bench.surge)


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
