@tool
extends HBoxContainer
## WS0 spike: the Spike tab. Three columns, one per check: the Live link, Fx in the editor, the
## inspector. Throwaway; see NOTES.md (WS0).

const LIVE: String = "res://tools/workshop_spike/live.tscn"
const FX_PREVIEW: Script = preload("res://tools/workshop_spike/fx_preview.gd")
const RESOURCE: String = "res://content/enemies/chaser.tres"
const EFFECTS: Array[StringName] = [&"spark-spray", &"halftone-explosion"]

var bridge: EditorDebuggerPlugin

var _log: Label
var _sent_at: int = 0
var _viewport: SubViewport
var _backdrop: ColorRect
var _fx: Node2D
var _fx_info: Label
var _insp_box: VBoxContainer
var _insp_status: Label
var _inspector: Control
var _last: Dictionary = {}  ## for the headless check: message name → data


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override(&"separation", 16)
	_build_link()
	_build_fx()
	_build_inspector()
	if bridge != null:
		bridge.got.connect(_on_got)
	_on_visibility()
	visibility_changed.connect(_on_visibility)
	if OS.get_environment("WORKSHOP_SPIKE_CHECK") == "1":
		_check.call_deferred()


func _column(title: String, stretch: float) -> VBoxContainer:
	var col: VBoxContainer = VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = stretch
	var l: Label = Label.new()
	l.text = title
	l.add_theme_font_size_override(&"font_size", 18)
	col.add_child(l)
	add_child(col)
	return col


func _button(parent: Control, text: String, f: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(f)
	parent.add_child(b)
	return b


# ---------------- 1. the link ----------------

func _build_link() -> void:
	var col: VBoxContainer = _column("1. Live link", 1.0)
	_button(col, "Run Live (play_custom_scene)", _run_live)
	_button(col, "Show Game view", func() -> void: EditorInterface.set_main_screen_editor("Game"))
	_button(col, "Ping", _ping)
	_button(col, "Spawn at random spot", _spawn)
	_button(col, "Stop", func() -> void: EditorInterface.stop_playing_scene())
	_log = Label.new()
	_log.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_log)


func _run_live() -> void:
	_note("launching %s" % LIVE)
	EditorInterface.play_custom_scene(LIVE)


func _ping() -> void:
	_sent_at = Time.get_ticks_usec()
	if bridge == null or not bridge.call(&"send", "ping", [_sent_at]):
		_note("ping: nothing running")


func _spawn() -> void:
	var at: Vector2 = Vector2(randf_range(100, 1180), randf_range(100, 620))
	if bridge == null or not bridge.call(&"send", "spawn", [at]):
		_note("spawn: nothing running")


func _on_got(message: String, data: Array) -> void:
	_last[message] = data
	match message:
		"pong":
			var rtt: float = (Time.get_ticks_usec() - int(data[0])) / 1000.0
			_note("pong: round trip %.1f ms, game frame %.2f ms, %d fps, frame %d" % [rtt, data[1], data[2], data[3]])
		_:
			_note("%s %s" % [message, data])


func _note(s: String) -> void:
	print("SPIKE: ", s)
	var lines: PackedStringArray = _log.text.split("\n", false)
	lines.append(s)
	if lines.size() > 14:
		lines = lines.slice(lines.size() - 14)
	_log.text = "\n".join(lines)


# ---------------- 2. Fx in the editor ----------------

func _build_fx() -> void:
	var col: VBoxContainer = _column("2. Effects in the editor", 2.0)
	var row: HBoxContainer = HBoxContainer.new()
	col.add_child(row)
	var pick: OptionButton = OptionButton.new()
	for e: StringName in EFFECTS:
		pick.add_item(String(e))
	pick.item_selected.connect(func(i: int) -> void: _fx.set(&"effect", EFFECTS[i]))
	row.add_child(pick)
	var back: OptionButton = OptionButton.new()
	back.add_item("Ink")
	back.add_item("Cream")
	back.item_selected.connect(func(i: int) -> void: _backdrop.color = Color("#0b0a12") if i == 0 else Color("#ece4d0"))
	row.add_child(back)
	var box: SubViewportContainer = SubViewportContainer.new()
	box.stretch = true
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size = Vector2(320, 240)
	col.add_child(box)
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(640, 400)
	box.add_child(_viewport)
	_backdrop = ColorRect.new()
	_backdrop.color = Color("#0b0a12")
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_viewport.add_child(_backdrop)
	_fx = FX_PREVIEW.new()
	_viewport.add_child(_fx)
	_fx_info = Label.new()
	col.add_child(_fx_info)
	box.resized.connect(func() -> void: _fx.set(&"center", box.size / 2.0))


func _process(_delta: float) -> void:
	if _fx != null and is_visible_in_tree():
		_fx_info.text = "running: %s" % [_fx.call(&"counts")]


## Nothing runs while the tab is hidden.
func _on_visibility() -> void:
	var on: bool = is_visible_in_tree()
	if _fx != null:
		_fx.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	if _viewport != null:
		_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if on else SubViewport.UPDATE_DISABLED


# ---------------- 3. the inspector ----------------

func _build_inspector() -> void:
	var col: VBoxContainer = _column("3. Inspector", 1.5)
	var l: Label = Label.new()
	l.text = RESOURCE
	col.add_child(l)
	_button(col, "Embedded EditorInspector", _embed_inspector)
	_button(col, "Main Inspector dock (edit_resource)", func() -> void:
		EditorInterface.edit_resource(load(RESOURCE)))
	_insp_status = Label.new()
	_insp_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_insp_status)
	_insp_box = VBoxContainer.new()
	_insp_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_insp_box)


func _embed_inspector() -> void:
	if _inspector != null:
		_inspector.queue_free()
		_inspector = null
	if not ClassDB.class_exists(&"EditorInspector") or not ClassDB.can_instantiate(&"EditorInspector"):
		_insp_status.text = "EditorInspector can't be created from a script."
		return
	_inspector = ClassDB.instantiate(&"EditorInspector")
	_inspector.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_insp_box.add_child(_inspector)
	if not _inspector.has_method(&"edit"):
		_insp_status.text = "EditorInspector made, but it has no edit() here."
		return
	_inspector.call(&"edit", load(RESOURCE))
	_insp_status.text = "Embedded inspector on %s. Change a value: is it marked unsaved, does Ctrl+Z undo it?" % RESOURCE.get_file()


# ---------------- headless check (WORKSHOP_SPIKE_CHECK=1) ----------------

func _check() -> void:
	var tree: SceneTree = get_tree()
	_on_visibility_force()
	print("SPIKE: inspector class_exists=%s can_instantiate=%s" % [ClassDB.class_exists(&"EditorInspector"),
		ClassDB.can_instantiate(&"EditorInspector")])
	_embed_inspector()
	print("SPIKE: inspector -> ", _insp_status.text)
	for e: StringName in EFFECTS:
		_fx.set(&"effect", e)
		await tree.create_timer(1.0).timeout
		_fx.call(&"_restart")
		await tree.create_timer(0.2).timeout
		var groups: int = _fx.find_children("*", "CanvasGroup", true, false).size()
		print("SPIKE: fx %s -> %s, canvas groups %d" % [e, _fx.call(&"counts"), groups])
	_run_live()
	var t: float = 0.0
	while not _last.has("hello") and t < 15.0:
		await tree.create_timer(0.25).timeout
		t += 0.25
	_ping()
	_spawn()
	t = 0.0
	while not (_last.has("pong") and _last.has("spawned")) and t < 5.0:
		await tree.create_timer(0.25).timeout
		t += 0.25
	print("SPIKE: link result -> ", _last)
	EditorInterface.stop_playing_scene()
	await tree.create_timer(0.5).timeout
	tree.quit()


## The headless editor never shows the tab; run the preview anyway.
func _on_visibility_force() -> void:
	_fx.process_mode = Node.PROCESS_MODE_INHERIT
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
