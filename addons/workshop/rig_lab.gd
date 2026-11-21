@tool
extends "res://addons/workshop/workspace.gd"
## The rig workspace (WS6). The rig's scene is opened in the editor and **every change goes through
## that open scene** with EditorUndoRedoManager (Ctrl+Z works; Save saves the scene); nothing here
## writes the .tscn. The canvas shows a copy of the rig that this workspace steps itself.
## - **Layers**: the parts as a tree. Drag one onto another to re-parent it (onto empty space: no
##   parent); ↑ ↓ change the draw order; the eye hides a part here, the lock keeps it from the canvas.
## - **Edit**: rest, or a pose (pick it in "Editing"). Drag a part's pivot to move it, its knob to
##   turn it; drag an aim's wedge edges to set its limits; drag sockets and chain ends. Sets: pick an
##   option to see it. Scrub blends between two poses.
## - **Live**: the rig runs: drag on the canvas to move the host (looseness, chains), aim at the
##   mouse, hit, tell, play a pose, play speed.
## - Add a part (from the selected one), a chain, a socket, an aim, a pose; remove the selected part.

const ACCENT: Color = Color("#ffd447")
const INK: Color = Color("#0b0a12")
const HANDLE: float = 5.0
const KNOB: float = 28.0  ## screen distance of the turn knob from the pivot
const WEDGE: float = 44.0
const PICK: float = 8.0

var _scene: Node  ## the open scene's root (our rig), checked before every change
var _copy: Rig  ## what the canvas shows
var _box: SubViewportContainer
var _vp: SubViewport
var _overlay: Control
var _layers: Tree
var _banner: HBoxContainer
var _mode: String = "edit"
var _target: StringName = &""  ## the pose being edited (&"" = rest)
var _selected: StringName = &""
var _hidden: Dictionary = {}  ## part id → true (here only)
var _locked: Dictionary = {}
var _options: Dictionary = {}  ## set → option, for the canvas
var _zoom: float = 3.0
var _pan: Vector2 = Vector2.ZERO
var _drag: Dictionary = {}
var _rebuild: bool = true
var _scrub: bool = false
var _scrub_a: StringName = &""
var _scrub_b: StringName = &""
var _scrub_k: float = 0.5
var _speed: float = 1.0
var _aim_mouse: bool = true
var _mouse_world: Vector2 = Vector2.ZERO
var _host_v: Vector2 = Vector2.ZERO
var _tell_t: float = 0.0
var _poses_row: HBoxContainer
var _target_pick: OptionButton
var _sets_row: HBoxContainer
var _live_row: HBoxContainer
var _edit_rows: Array[Control] = []
var _status: Label
var _framed: bool = false


func _ready() -> void:
	super()
	if view == null:
		return
	_banner = HBoxContainer.new()
	add_child(_banner)
	var l: Label = Label.new()
	l.text = "This rig's scene isn't the one open in the editor."
	_banner.add_child(l)
	_button(_banner, "Open it", "open", _open_scene)
	_build_bar()
	_build_main()
	_build_lower()
	_status = Label.new()
	_status.modulate = DIM
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_status)
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.version_changed.connect(_queue_rebuild)
	ur.history_changed.connect(_queue_rebuild)
	_open_scene()


# ---------------- the scene open in the editor ----------------

func _open_scene() -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null or root.scene_file_path != path:
		EditorInterface.open_scene_from_path(path)
		_back_to_workshop()
	_rebuild = true


func _back_to_workshop() -> void:
	await get_tree().process_frame
	EditorInterface.set_main_screen_editor("Workshop")
	await get_tree().create_timer(0.1).timeout
	EditorInterface.set_main_screen_editor("Workshop")


## The open scene's root if it's our rig, else null (and every change is refused).
func _root() -> Rig:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root != null and root.scene_file_path == path and root is Rig:
		return root
	return null


func save() -> bool:
	if _root() == null:
		_say("Open the rig's scene first.")
		return false
	EditorInterface.save_scene()
	return true


func _queue_rebuild() -> void:
	_rebuild = true


# ---------------- building the panel ----------------

func _build_bar() -> void:
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override(&"separation", 8)
	add_child(r)
	var tabs: TabBar = TabBar.new()
	tabs.add_tab("Edit")
	tabs.add_tab("Live")
	tabs.tab_changed.connect(func(i: int) -> void:
		_mode = "edit" if i == 0 else "live"
		_live_row.visible = _mode == "live"
		for c: Control in _edit_rows:
			c.visible = _mode == "edit"
		_rebuild = true)
	r.add_child(tabs)
	var l: Label = Label.new()
	l.text = "Editing"
	r.add_child(l)
	_target_pick = OptionButton.new()
	_target_pick.item_selected.connect(func(i: int) -> void:
		_target = StringName(_target_pick.get_item_metadata(i))
		_scrub = false)
	r.add_child(_target_pick)
	_button(r, "Frame", "search", _frame)


func _build_main() -> void:
	var row: HBoxContainer = HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.custom_minimum_size.y = 360
	add_child(row)
	var left: VBoxContainer = VBoxContainer.new()
	left.custom_minimum_size.x = 190
	row.add_child(left)
	_layers = Tree.new()
	_layers.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_layers.hide_root = true
	_layers.select_mode = Tree.SELECT_ROW
	_layers.item_selected.connect(func() -> void: _select(StringName(_layers.get_selected().get_metadata(0))))
	_layers.button_clicked.connect(_on_layer_button)
	_layers.set_drag_forwarding(_layer_drag, _layer_can_drop, _layer_drop)
	left.add_child(_layers)
	var lr: HBoxContainer = HBoxContainer.new()
	left.add_child(lr)
	_button(lr, "", "down", func() -> void: _reorder(1), "Draw it later (over its neighbour)")
	_button(lr, "", "right", func() -> void: _reorder(-1), "Draw it earlier (under its neighbour)")
	_button(lr, "Remove", "stop", _remove_part, "Remove the selected part")
	var stack: Control = Control.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.clip_contents = true
	row.add_child(stack)
	var back: ColorRect = ColorRect.new()
	back.color = INK
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(back)
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(_box)
	_vp = SubViewport.new()
	_vp.transparent_bg = true
	_box.add_child(_vp)
	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.focus_mode = Control.FOCUS_CLICK
	_overlay.draw.connect(_draw_overlay)
	_overlay.gui_input.connect(_input_canvas)
	stack.add_child(_overlay)


func _build_lower() -> void:
	var add: HBoxContainer = HBoxContainer.new()
	add.add_theme_constant_override(&"separation", 6)
	add_child(add)
	_edit_rows.append(add)
	var l: Label = Label.new()
	l.text = "Add"
	add.add_child(l)
	_button(add, "Part", "rigs", _add_part, "A new part under the selected one (a bar to shape in the inspector)")
	_button(add, "Chain", "waves", _add_chain, "A hanging chain from the selected part")
	_button(add, "Socket", "things", _add_socket, "A socket on the selected part")
	_button(add, "Aim", "weapons", _add_aim, "The selected part turns toward the player, within limits")
	_button(add, "Pose", "effects", _add_pose, "A new pose (then pick it in Editing and move parts)")
	_poses_row = HBoxContainer.new()
	_poses_row.add_theme_constant_override(&"separation", 6)
	add_child(_poses_row)
	_sets_row = HBoxContainer.new()
	_sets_row.add_theme_constant_override(&"separation", 6)
	add_child(_sets_row)
	_live_row = HBoxContainer.new()
	_live_row.add_theme_constant_override(&"separation", 6)
	_live_row.visible = false
	add_child(_live_row)
	var sl: Label = Label.new()
	sl.text = "Speed"
	_live_row.add_child(sl)
	var sp: HSlider = HSlider.new()
	sp.min_value = 0.1
	sp.max_value = 2.0
	sp.step = 0.05
	sp.value = 1.0
	sp.custom_minimum_size.x = 100
	sp.value_changed.connect(func(v: float) -> void: _speed = v)
	_live_row.add_child(sp)
	var aim: CheckBox = CheckBox.new()
	aim.text = "Aim at mouse"
	aim.button_pressed = true
	aim.toggled.connect(func(on: bool) -> void: _aim_mouse = on)
	_live_row.add_child(aim)
	_button(_live_row, "Hit", "enemies", func() -> void: if _copy != null: _copy.hit())
	_button(_live_row, "Tell", "effects", func() -> void: _tell_t = 1.0)
	_button(_live_row, "Wobble", "waves", func() -> void: _host_v = Vector2(900, -300))
	_button(_live_row, "Reset", "reload", func() -> void: _rebuild = true)


func _say(s: String) -> void:
	if _status != null:
		_status.text = s


# ---------------- the copy on the canvas ----------------

func _process(delta: float) -> void:
	if _vp == null or not is_visible_in_tree():
		return
	var root: Rig = _root()
	_banner.visible = root == null
	if _rebuild:
		_rebuild = false
		_make_copy(root)
	if _copy == null:
		_overlay.queue_redraw()
		return
	_vp.canvas_transform = Transform2D(0.0, Vector2(_zoom, _zoom), 0.0, _overlay.size / 2.0 + _pan)
	if _mode == "edit":
		_copy.position = Vector2.ZERO
		_copy.has_target = false
		_copy.tell = 0.0
		if _scrub:
			_copy._pose = { "name": _scrub_b, "from": _scrub_a, "k": _scrub_k, "time": 1.0 }
		else:
			_copy._pose = { "name": _target, "from": _target, "k": 1.0, "time": 1.0 }
		_copy._t = 0.0
		_copy._step(0.0, true)
	else:
		_host_v *= exp(-delta * 4.0)
		if _drag.get("kind", "") != "host":
			_copy.position += _host_v * delta
			_copy.position = _copy.position.lerp(Vector2.ZERO, 1.0 - exp(-delta * 2.0)) if _host_v.length() < 5.0 else _copy.position
		_copy.has_target = _aim_mouse
		_copy.target = _mouse_world
		_copy.heading = _host_v
		_tell_t = maxf(0.0, _tell_t - delta)
		_copy.tell = _tell_t
		_copy._step(delta * _speed, false)
	for p: RigPart in _copy._parts:
		if _hidden.has(p.part_id):
			p.visible = false
	_overlay.queue_redraw()


func _make_copy(root: Rig) -> void:
	if _copy != null:
		_copy.queue_free()
		_copy = null
	if root == null:
		return
	var packed: PackedScene = PackedScene.new()  # (owned nodes only: the editor adds its own to open scenes)
	if packed.pack(root) != OK:
		return
	_copy = packed.instantiate() as Rig
	if _copy == null:
		return
	_copy.process_mode = Node.PROCESS_MODE_DISABLED  # stepped by hand (in the editor it'd snap to rest)
	if _mode == "edit":
		_copy.motions = []  # rest and poses without motion on top
	_vp.add_child(_copy)
	for s: StringName in _options:
		_copy.set_option(s, _options[s])
	_fill_layers(root)
	_fill_poses(root)
	_fill_sets(root)
	if not _framed:
		_framed = true
		_frame.call_deferred()


func _frame() -> void:
	if _copy == null:
		return
	var r: Rect2 = Rect2()
	var first: bool = true
	for p: RigPart in _copy._parts:
		var q: Vector2 = Vector2(p.wx, p.wy)
		r = Rect2(q, Vector2.ZERO) if first else r.expand(q)
		first = false
	r = r.grow(30.0)
	_zoom = clampf(minf(_overlay.size.x / maxf(r.size.x, 1.0), _overlay.size.y / maxf(r.size.y, 1.0)), 0.3, 12.0)
	_pan = -r.get_center() * _zoom


func _to_screen(w: Vector2) -> Vector2:
	return _overlay.size / 2.0 + _pan + w * _zoom


func _to_world(s: Vector2) -> Vector2:
	return (s - _overlay.size / 2.0 - _pan) / _zoom


func _part(id: StringName) -> RigPart:
	return _copy._by_id.get(id) if _copy != null else null


## The scene's node for a part of the copy (same name, same place).
func _real(id: StringName) -> RigPart:
	var root: Rig = _root()
	if root == null:
		return null
	for n: Node in root.get_children():
		if n is RigPart and (n as RigPart).part_id == id:
			return n
	return null


## The frame a part is placed in: its parent's (or the host's).
func _parent_frame(p: RigPart) -> Dictionary:
	var par: RigPart = _part(p.parent_id)
	if par == null:
		return { "w": _copy.global_position, "rot": _copy.global_rotation, "sx": -1.0 if _copy.flip < 0.0 else 1.0, "s": 1.0 }
	return { "w": Vector2(par.wx, par.wy), "rot": par.wrot, "sx": par.wsx, "s": par.wscale }


func _aim_of(id: StringName) -> RigAim:
	for a: RigAim in _copy.aims:
		if a != null and a.part == id:
			return a
	return null


# ---------------- drawing the handles ----------------

func _draw_overlay() -> void:
	var c: Control = _overlay
	var font: Font = get_theme_default_font()
	if _copy == null:
		c.draw_string(font, Vector2(12, 24), "Open the rig's scene to edit it here.", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM)
		return
	c.draw_line(_to_screen(Vector2(-12, 0)), _to_screen(Vector2(12, 0)), Color(1, 1, 1, 0.15))
	c.draw_line(_to_screen(Vector2(0, -12)), _to_screen(Vector2(0, 12)), Color(1, 1, 1, 0.15))
	if _mode == "live":
		c.draw_string(font, Vector2(8, 16), "Drag to move the host. Aim follows the mouse.", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
		return
	for ch: RigChain in _copy._chains:
		var a: Vector2 = _copy._part_point(ch.from_part, ch.from_at).p
		c.draw_circle(_to_screen(a), 4.0, Color("#35e0c0"))
		if ch.to_part != &"":
			c.draw_circle(_to_screen(_copy._part_point(ch.to_part, ch.to_at).p), 4.0, Color("#35e0c0"))
	for s: RigSocket in _copy._sockets:
		var q: Vector2 = _to_screen(s.global_position)
		c.draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color("#ff7fbf"), false, 2.0)
	for p: RigPart in _copy._parts:
		if _hidden.has(p.part_id) or _locked.has(p.part_id):
			continue
		var q: Vector2 = _to_screen(Vector2(p.wx, p.wy))
		var sel: bool = p.part_id == _selected
		if sel:
			for art: Node in p.get_children():  # its outline
				if art is Polygon2D and (art as Polygon2D).polygon.size() >= 3:
					var pts: PackedVector2Array = []
					for v: Vector2 in (art as Polygon2D).polygon:
						pts.append(_to_screen(p.global_transform * ((art as Polygon2D).transform * v)))
					pts.append(pts[0])
					c.draw_polyline(pts, Color(ACCENT, 0.8), 1.0)
			var knob: Vector2 = q + Vector2.from_angle(p.wrot) * KNOB
			c.draw_line(q, knob, Color(ACCENT, 0.6), 1.0)
			c.draw_circle(knob, HANDLE, ACCENT)
			var aim: RigAim = _aim_of(p.part_id)
			if aim != null:
				var lim: Vector2 = aim.limits if aim.has_limits else (p.limits if p.has_limits else Vector2(-PI, PI))
				var f: Dictionary = _parent_frame(p)
				var base: float = _base_rot(p)
				var a0: float = f.rot + f.sx * (base + lim.x)
				var a1: float = f.rot + f.sx * (base + lim.y)
				c.draw_arc(q, WEDGE, minf(a0, a1), maxf(a0, a1), 32, Color("#9a7bff", 0.7), 2.0)
				c.draw_line(q, q + Vector2.from_angle(a0) * WEDGE, Color("#9a7bff"), 1.5)
				c.draw_line(q, q + Vector2.from_angle(a1) * WEDGE, Color("#9a7bff"), 1.5)
				c.draw_circle(q + Vector2.from_angle(a0) * WEDGE, HANDLE - 1.0, Color("#9a7bff"))
				c.draw_circle(q + Vector2.from_angle(a1) * WEDGE, HANDLE - 1.0, Color("#9a7bff"))
			c.draw_string(font, q + Vector2(8, -8), String(p.part_id), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, ACCENT)
		c.draw_rect(Rect2(q - Vector2(HANDLE, HANDLE) * (1.0 if sel else 0.7), Vector2(HANDLE, HANDLE) * 2.0 * (1.0 if sel else 0.7)),
			ACCENT if sel else Color.WHITE, not sel, -1.0 if sel else 1.5)
	var what: String = "rest" if _target == &"" else "pose “%s”" % _target
	c.draw_string(font, Vector2(8, 16), "Editing %s%s" % [what, "   (scrubbing)" if _scrub else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)


## A part's own turn in what's being edited (rest or the pose), before aims.
func _base_rot(p: RigPart) -> float:
	var pose: RigPose = _copy._poses.get(_target)
	var pp: RigPartPose = pose.of(p.part_id) if pose != null else null
	return pp.value("rot", p.rest_rot) if pp != null else p.rest_rot


# ---------------- canvas input ----------------

func _input_canvas(e: InputEvent) -> void:
	var mb: InputEventMouseButton = e as InputEventMouseButton
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var before: Vector2 = _to_world(mb.position)
			_zoom = clampf(_zoom * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.3, 16.0)
			_pan += (mb.position - _to_screen(before))
			_overlay.accept_event()
			return
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_drag = { "kind": "pan" } if mb.pressed else {}
			_overlay.accept_event()
			return
		if mb.button_index != MOUSE_BUTTON_LEFT or _copy == null:
			return
		if mb.pressed:
			_drag = _pick(mb.position)
			if _drag.get("part", &"") != &"":
				_select(_drag.part)
		else:
			if not _drag.is_empty() and _drag.get("moved", false):
				_commit_drag()
			_drag = {}
		_overlay.accept_event()
	elif mm != null:
		_mouse_world = _to_world(mm.position)
		if _drag.is_empty():
			return
		_drag.moved = true
		match str(_drag.kind):
			"pan":
				_pan += mm.relative
			"host":
				_copy.position += mm.relative / _zoom
				_host_v = mm.velocity / _zoom
			_:
				_preview_drag(_to_world(mm.position))


## What's under the mouse: a handle of the selected part first, then pivots, sockets, chain ends,
## then a part's art.
func _pick(s: Vector2) -> Dictionary:
	if _mode == "live":
		return { "kind": "host" }
	var sel: RigPart = _part(_selected)
	if sel != null and not _locked.has(_selected):
		var q: Vector2 = _to_screen(Vector2(sel.wx, sel.wy))
		if s.distance_to(q + Vector2.from_angle(sel.wrot) * KNOB) <= PICK:
			return { "kind": "turn", "part": _selected }
		var aim: RigAim = _aim_of(_selected)
		if aim != null:
			var lim: Vector2 = aim.limits if aim.has_limits else (sel.limits if sel.has_limits else Vector2(-PI, PI))
			var f: Dictionary = _parent_frame(sel)
			for i: int in 2:
				var a: float = f.rot + f.sx * (_base_rot(sel) + (lim.x if i == 0 else lim.y))
				if s.distance_to(q + Vector2.from_angle(a) * WEDGE) <= PICK:
					return { "kind": "limit", "part": _selected, "end": i }
	for p: RigPart in _copy._parts:
		if _hidden.has(p.part_id) or _locked.has(p.part_id):
			continue
		if s.distance_to(_to_screen(Vector2(p.wx, p.wy))) <= PICK:
			return { "kind": "move", "part": p.part_id }
	for i: int in _copy._sockets.size():
		if s.distance_to(_to_screen(_copy._sockets[i].global_position)) <= PICK:
			return { "kind": "socket", "index": i }
	for i: int in _copy._chains.size():
		var ch: RigChain = _copy._chains[i]
		if s.distance_to(_to_screen(_copy._part_point(ch.from_part, ch.from_at).p)) <= PICK:
			return { "kind": "chain_from", "index": i }
		if ch.to_part != &"" and s.distance_to(_to_screen(_copy._part_point(ch.to_part, ch.to_at).p)) <= PICK:
			return { "kind": "chain_to", "index": i }
	var w: Vector2 = _to_world(s)
	var best: RigPart = null
	for p: RigPart in _copy._parts:  # the art under the mouse, topmost
		if _hidden.has(p.part_id) or _locked.has(p.part_id) or not p.visible:
			continue
		for art: Node in p.get_children():
			if art is Polygon2D and Geometry2D.is_point_in_polygon((p.global_transform * (art as Polygon2D).transform).affine_inverse() * w, (art as Polygon2D).polygon):
				if best == null or p.z_index >= best.z_index:
					best = p
	if best != null:
		return { "kind": "select", "part": best.part_id }
	return {}


## While dragging: change the copy (or a shared pose / aim resource) so the canvas follows; the
## change goes into the scene, as one undo step, on release.
func _preview_drag(w: Vector2) -> void:
	match str(_drag.kind):
		"move":
			var p: RigPart = _part(_drag.part)
			var f: Dictionary = _parent_frame(p)
			var local: Vector2 = RigEdit.to_parent_local(w, f.w, f.rot, f.sx, f.s).snappedf(0.5)
			_drag.value = local
			_set_channels(p, local, NAN, true)
		"turn":
			var p: RigPart = _part(_drag.part)
			var f: Dictionary = _parent_frame(p)
			var q: Vector2 = Vector2(p.wx, p.wy)
			var rot: float = snappedf(RigEdit.local_rot((w - q).angle(), f.rot, f.sx), deg_to_rad(1.0))
			_drag.value = rot
			_set_channels(p, Vector2.INF, rot, true)
		"limit":
			var p: RigPart = _part(_drag.part)
			var f: Dictionary = _parent_frame(p)
			var v: float = snappedf(wrapf(RigEdit.local_rot((w - Vector2(p.wx, p.wy)).angle(), f.rot, f.sx) - _base_rot(p), -PI, PI), 0.01)
			_drag.value = v
		"socket":
			var s: RigSocket = _copy._sockets[_drag.index]
			var p: RigPart = _part(s.part_id)
			var local: Vector2 = RigEdit.to_parent_local(w, Vector2(p.wx, p.wy), p.wrot, p.wsx, p.wscale).snappedf(0.5) if p != null else w
			_drag.value = local
			s.at = local
		"chain_from", "chain_to":
			var ch: RigChain = _copy._chains[_drag.index]
			var pid: StringName = ch.from_part if _drag.kind == "chain_from" else ch.to_part
			var p: RigPart = _part(pid)
			var local: Vector2 = RigEdit.to_parent_local(w, Vector2(p.wx, p.wy), p.wrot, p.wsx, p.wscale).snappedf(0.5) if p != null else w
			_drag.value = local
			ch.set(&"from_at" if _drag.kind == "chain_from" else &"to_at", local)


## Put a position (Vector2.INF: unchanged) and/or a turn (NAN: unchanged) on the copy's part, at
## rest or in the edited pose. (Only for the copy; poses are only previewed by the scene commit.)
func _set_channels(p: RigPart, pos: Vector2, rot: float, _preview: bool) -> void:
	if _target == &"":
		if pos != Vector2.INF:
			p.rest = pos
		if not is_nan(rot):
			p.rest_rot = rot
		return
	var pose: RigPose = _copy._poses.get(_target)
	if pose == null:
		return
	var pp: RigPartPose = _drag.get("preview_pp")
	if pp == null:  # a stand-in on the copy's pose list while dragging (the real one changes on release)
		var orig: RigPartPose = pose.of(p.part_id)
		pp = orig.duplicate() if orig != null else RigPartPose.from_dict(String(p.part_id), {})
		var shown: RigPose = pose.duplicate()
		var list: Array[RigPartPose] = []
		for q: RigPartPose in pose.parts:
			if q.part != p.part_id:
				list.append(q)
		list.append(pp)
		shown.parts = list
		_copy._poses[_target] = shown
		_drag.preview_pp = pp
	if pos != Vector2.INF:
		pp.set_x = true
		pp.set_y = true
		pp.x = pos.x
		pp.y = pos.y
	if not is_nan(rot):
		pp.set_rot = true
		pp.rot = rot


## A drag ends: the change goes into the open scene as one undo step.
func _commit_drag() -> void:
	var root: Rig = _root()
	if root == null or not _drag.has("value"):
		_say("Open the rig's scene to keep changes.")
		_rebuild = true
		return
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	match str(_drag.kind):
		"move", "turn":
			var real: RigPart = _real(_drag.part)
			if real == null:
				return
			var is_pos: bool = _drag.kind == "move"
			if _target == &"":
				var prop: StringName = &"rest" if is_pos else &"rest_rot"
				ur.create_action("%s %s" % ["Move" if is_pos else "Turn", _drag.part], UndoRedo.MERGE_DISABLE, root)
				ur.add_do_property(real, prop, _drag.value)
				ur.add_undo_property(real, prop, real.get(prop))
				ur.commit_action()
			else:
				_commit_pose_channel(root, _drag.part, _drag.value if is_pos else Vector2.INF, NAN if is_pos else float(_drag.value))
		"limit":
			var aim: RigAim = null
			for a: RigAim in root.aims:
				if a != null and a.part == _drag.part:
					aim = a
			if aim == null:
				return
			var real_p: RigPart = _real(_drag.part)
			var lim: Vector2 = aim.limits if aim.has_limits else (real_p.limits if real_p != null and real_p.has_limits else Vector2(-PI, PI))
			if _drag.end == 0:
				lim.x = _drag.value
			else:
				lim.y = _drag.value
			if lim.x > lim.y:
				lim = Vector2(lim.y, lim.x)
			ur.create_action("Aim limits of %s" % _drag.part, UndoRedo.MERGE_DISABLE, root)
			ur.add_do_property(aim, &"has_limits", true)
			ur.add_do_property(aim, &"limits", lim)
			ur.add_undo_property(aim, &"has_limits", aim.has_limits)
			ur.add_undo_property(aim, &"limits", aim.limits)
			ur.commit_action()
		"socket":
			var name_s: String = _copy._sockets[_drag.index].name
			var real_s: Node = root.get_node_or_null(NodePath(name_s))
			if real_s != null:
				ur.create_action("Move socket", UndoRedo.MERGE_DISABLE, root)
				ur.add_do_property(real_s, &"at", _drag.value)
				ur.add_undo_property(real_s, &"at", real_s.get(&"at"))
				ur.commit_action()
		"chain_from", "chain_to":
			var name_c: String = _copy._chains[_drag.index].name
			var real_c: Node = root.get_node_or_null(NodePath(name_c))
			var prop_c: StringName = &"from_at" if _drag.kind == "chain_from" else &"to_at"
			if real_c != null:
				ur.create_action("Move chain end", UndoRedo.MERGE_DISABLE, root)
				ur.add_do_property(real_c, prop_c, _drag.value)
				ur.add_undo_property(real_c, prop_c, real_c.get(prop_c))
				ur.commit_action()
	view.call(&"mark_edited")
	_rebuild = true


## A part's position and/or turn in the edited pose, in the scene (adds the part to the pose if
## it wasn't in it).
func _commit_pose_channel(root: Rig, part: StringName, pos: Vector2, rot: float) -> void:
	var pose: RigPose = null
	for q: RigPose in root.poses:
		if q != null and q.name == _target:
			pose = q
	if pose == null:
		return
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Pose %s: %s" % [_target, part], UndoRedo.MERGE_DISABLE, root)
	var pp: RigPartPose = pose.of(part)
	if pp == null:
		pp = RigPartPose.from_dict(String(part), {})
		var list: Array[RigPartPose] = pose.parts.duplicate()
		list.append(pp)
		ur.add_do_property(pose, &"parts", list)
		ur.add_undo_property(pose, &"parts", pose.parts.duplicate())
		ur.add_do_reference(pp)
	if pos != Vector2.INF:
		for k: String in ["x", "y"]:
			ur.add_do_property(pp, StringName("set_" + k), true)
			ur.add_do_property(pp, StringName(k), pos.x if k == "x" else pos.y)
			ur.add_undo_property(pp, StringName("set_" + k), pp.get("set_" + k))
			ur.add_undo_property(pp, StringName(k), pp.get(k))
	if not is_nan(rot):
		ur.add_do_property(pp, &"set_rot", true)
		ur.add_do_property(pp, &"rot", rot)
		ur.add_undo_property(pp, &"set_rot", pp.set_rot)
		ur.add_undo_property(pp, &"rot", pp.rot)
	ur.commit_action()


# ---------------- selection and Layers ----------------

func _select(id: StringName) -> void:
	_selected = id
	var real: RigPart = _real(id)
	if real != null:
		view.call(&"inspect", real, "%s · %s" % [path.get_file(), id])
	var it: TreeItem = _layers.get_root().get_first_child() if _layers.get_root() != null else null
	while it != null:
		if StringName(it.get_metadata(0)) == id and _layers.get_selected() != it:
			_layers.set_selected(it, 0)
		it = it.get_next_in_tree()


func _parts_list(root: Rig) -> Array:
	var out: Array = []
	for n: Node in root.get_children():
		if n is RigPart:
			out.append({ "id": (n as RigPart).part_id, "parent": (n as RigPart).parent_id })
	return out


func _fill_layers(root: Rig) -> void:
	_layers.clear()
	var top: TreeItem = _layers.create_item()
	var items: Dictionary = {}
	var parts: Array = _parts_list(root)
	for row: Dictionary in RigEdit.layer_rows(parts):
		var real: RigPart = _real(row.id)
		var parent_item: TreeItem = top
		if real != null and items.has(real.parent_id):
			parent_item = items[real.parent_id]
		var it: TreeItem = _layers.create_item(parent_item)
		it.set_text(0, "%s   z%d" % [row.id, real.z_index if real != null else 0])
		it.set_metadata(0, row.id)
		it.add_button(0, ICONS.get_icon("search", DIM if _hidden.has(row.id) else Color.WHITE), 0, false, "Show / hide here")
		it.add_button(0, ICONS.get_icon("pin", ACCENT if _locked.has(row.id) else DIM), 1, false, "Lock (not picked on the canvas)")
		items[row.id] = it
	if items.has(_selected):
		_layers.set_selected(items[_selected], 0)


func _on_layer_button(item: TreeItem, _col: int, id: int, _mb: int) -> void:
	var part: StringName = StringName(item.get_metadata(0))
	var d: Dictionary = _hidden if id == 0 else _locked
	if d.has(part):
		d.erase(part)
	else:
		d[part] = true
	_rebuild = true


func _layer_drag(at: Vector2) -> Variant:
	var it: TreeItem = _layers.get_item_at_position(at)
	if it == null:
		return null
	var l: Label = Label.new()
	l.text = String(it.get_metadata(0))
	_layers.set_drag_preview(l)
	return { "rig_part": StringName(it.get_metadata(0)) }


func _layer_can_drop(_at: Vector2, data: Variant) -> bool:
	_layers.drop_mode_flags = Tree.DROP_MODE_ON_ITEM
	return data is Dictionary and (data as Dictionary).has("rig_part")


## Dropped onto a part: becomes its child; onto empty space: no parent. (Never under itself.)
func _layer_drop(at: Vector2, data: Variant) -> void:
	var root: Rig = _root()
	if root == null:
		return
	var part: StringName = data.rig_part
	var it: TreeItem = _layers.get_item_at_position(at)
	var parent: StringName = StringName(it.get_metadata(0)) if it != null else &""
	if parent == part or (parent != &"" and RigEdit.is_under(_parts_list(root), parent, part)):
		_say("A part can't go under itself.")
		return
	var real: RigPart = _real(part)
	if real == null or real.parent_id == parent:
		return
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Re-parent %s" % part, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_property(real, &"parent_id", parent)
	ur.add_undo_property(real, &"parent_id", real.parent_id)
	ur.commit_action()
	view.call(&"mark_edited")


## Draw order: swap z with the next part up (dir 1) or down (-1) in z.
func _reorder(dir: int) -> void:
	var root: Rig = _root()
	var real: RigPart = _real(_selected)
	if root == null or real == null:
		return
	var others: Array[RigPart] = []
	for n: Node in root.get_children():
		if n is RigPart and n != real:
			others.append(n)
	var z: int = real.z_index
	var to: int = z + dir
	var swap: RigPart = null
	for o: RigPart in others:
		if o.z_index == to:
			swap = o
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Draw order of %s" % _selected, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_property(real, &"z_index", to)
	ur.add_undo_property(real, &"z_index", z)
	if swap != null:
		ur.add_do_property(swap, &"z_index", z)
		ur.add_undo_property(swap, &"z_index", to)
	ur.commit_action()
	view.call(&"mark_edited")


# ---------------- adding and removing ----------------

func _ids(root: Rig) -> Array:
	var out: Array = []
	for n: Node in root.get_children():
		if n is RigPart:
			out.append((n as RigPart).part_id)
		elif n is RigChain:
			out.append((n as RigChain).chain_id)
		elif n is RigSocket:
			out.append((n as RigSocket).socket_id)
	return out


## Adds `node` (and its children) to the open scene as one undo step.
func _add_node(root: Rig, node: Node, action: String) -> void:
	node.name = String(node.name).to_pascal_case()
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action(action, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(root, &"add_child", node, true)
	ur.add_do_method(node, &"set_owner", root)
	for c: Node in node.get_children():
		ur.add_do_method(c, &"set_owner", root)
	ur.add_do_reference(node)
	ur.add_undo_method(root, &"remove_child", node)
	ur.commit_action()
	view.call(&"mark_edited")


func _need_root() -> Rig:
	var root: Rig = _root()
	if root == null:
		_say("Open the rig's scene first (the button at the top).")
	return root


func _add_part() -> void:
	var root: Rig = _need_root()
	if root == null:
		return
	var id: StringName = RigEdit.unique_id(_ids(root), "part")
	var p: RigPart = RigPart.new()
	p.name = String(id)
	p.part_id = id
	var sel: RigPart = _real(_selected)
	var top: int = 0
	for n: Node in root.get_children():
		if n is RigPart:
			top = maxi(top, (n as RigPart).z_index)
	p.z_index = top + 1
	var length: float = 20.0
	if sel != null:
		p.parent_id = sel.part_id
		p.rest = Vector2(_reach(sel), 0.0)
	var art: Polygon2D = Polygon2D.new()
	art.name = "Art"
	art.color = root.rig_color
	art.polygon = PackedVector2Array([Vector2(0, -4), Vector2(length, -4), Vector2(length, 4), Vector2(0, 4)])  # a bar from the pivot
	p.add_child(art)
	_add_node(root, p, "Add part %s" % id)
	_selected = id
	_say("Added %s. Drag its pivot or knob; shape its Art polygon in the inspector (Open in dock)." % id)


## How far along +x a part's art reaches (where a child part starts).
func _reach(p: RigPart) -> float:
	var r: float = 0.0
	for c: Node in p.get_children():
		if c is Polygon2D:
			for v: Vector2 in (c as Polygon2D).polygon:
				r = maxf(r, v.x)
	return r if r > 0.0 else 16.0


func _add_chain() -> void:
	var root: Rig = _need_root()
	if root == null:
		return
	var sel: RigPart = _real(_selected)
	var c: RigChain = RigChain.new()
	var id: StringName = RigEdit.unique_id(_ids(root), "chain")
	c.name = String(id)
	c.chain_id = id
	c.from_part = sel.part_id if sel != null else &""
	c.from_at = Vector2(_reach(sel), 0.0) if sel != null else Vector2.ZERO
	c.length = 60.0
	c.segments = 8
	c.width = 2.0
	c.default_color = root.rig_color
	c.z_index = -1
	_add_node(root, c, "Add chain %s" % id)


func _add_socket() -> void:
	var root: Rig = _need_root()
	if root == null:
		return
	var sel: RigPart = _real(_selected)
	var s: RigSocket = RigSocket.new()
	var id: StringName = RigEdit.unique_id(_ids(root), "socket")
	s.name = String(id)
	s.socket_id = id
	s.part_id = sel.part_id if sel != null else &""
	s.at = Vector2(_reach(sel), 0.0) if sel != null else Vector2.ZERO
	_add_node(root, s, "Add socket %s" % id)


func _add_aim() -> void:
	var root: Rig = _need_root()
	if root == null or _selected == &"":
		_say("Pick a part first.")
		return
	var a: RigAim = RigAim.new()
	a.part = _selected
	a.has_limits = true
	a.limits = Vector2(-0.8, 0.8)
	var list: Array[RigAim] = root.aims.duplicate()
	list.append(a)
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Add aim on %s" % _selected, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_property(root, &"aims", list)
	ur.add_undo_property(root, &"aims", root.aims.duplicate())
	ur.add_do_reference(a)
	ur.commit_action()
	view.call(&"mark_edited")
	_say("%s aims at the player now: drag the purple wedge's ends to set how far it turns. Try it in Live." % _selected)


func _add_pose() -> void:
	var root: Rig = _need_root()
	if root == null:
		return
	var names: Array = []
	for q: RigPose in root.poses:
		if q != null:
			names.append(q.name)
	var pose: RigPose = RigPose.new()
	pose.name = RigEdit.unique_id(names, "pose")
	var list: Array[RigPose] = root.poses.duplicate()
	list.append(pose)
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Add pose %s" % pose.name, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_property(root, &"poses", list)
	ur.add_undo_property(root, &"poses", root.poses.duplicate())
	ur.add_do_reference(pose)
	ur.commit_action()
	view.call(&"mark_edited")
	_target = pose.name
	_say("Editing pose “%s”: move and turn parts; rest stays as it was. Rename it in the inspector." % pose.name)
	view.call(&"inspect", pose, "%s · pose %s" % [path.get_file(), pose.name])


func _remove_part() -> void:
	var root: Rig = _need_root()
	var real: RigPart = _real(_selected)
	if root == null or real == null:
		return
	if view.call(&"inspected") == real:
		view.call(&"inspect", null, "")
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action("Remove part %s" % _selected, UndoRedo.MERGE_DISABLE, root)
	ur.add_do_method(root, &"remove_child", real)
	ur.add_undo_method(root, &"add_child", real, true)
	ur.add_undo_method(root, &"move_child", real, real.get_index())
	ur.add_undo_method(real, &"set_owner", root)
	for c: Node in real.get_children():
		ur.add_undo_method(c, &"set_owner", root)
	ur.add_undo_reference(real)
	ur.commit_action()
	view.call(&"mark_edited")
	_selected = &""


# ---------------- poses and sets rows ----------------

func _fill_poses(root: Rig) -> void:
	var names: Array[StringName] = []
	for q: RigPose in root.poses:
		if q != null:
			names.append(q.name)
	_target_pick.clear()
	_target_pick.add_item("Rest")
	_target_pick.set_item_metadata(0, "")
	for n: StringName in names:
		_target_pick.add_item("Pose: " + String(n))
		_target_pick.set_item_metadata(_target_pick.item_count - 1, String(n))
	if not names.has(_target):
		_target = &""
	_target_pick.select(0 if _target == &"" else names.find(_target) + 1)
	for c: Node in _poses_row.get_children():
		c.queue_free()
	var l: Label = Label.new()
	l.text = "Poses"
	_poses_row.add_child(l)
	for n: StringName in names:
		var b: Button = Button.new()
		b.text = String(n)
		b.tooltip_text = "Edit it (Live: play it)"
		b.pressed.connect(func() -> void:
			if _mode == "live":
				_copy.set_pose(n)
			else:
				_target = n
				_scrub = false
				_target_pick.select(names.find(n) + 1)
				for q: RigPose in root.poses:
					if q != null and q.name == n:
						view.call(&"inspect", q, "%s · pose %s" % [path.get_file(), n]))
		_poses_row.add_child(b)
	if _mode == "live":
		var rest: Button = Button.new()
		rest.text = "rest"
		rest.pressed.connect(func() -> void: _copy.set_pose(&""))
		_poses_row.add_child(rest)
	if names.size() >= 1 and _mode == "edit":
		var all: Array = [&""] + names
		var labels: Array = ["rest"] + names.map(func(x: StringName) -> String: return String(x))
		var sl: Label = Label.new()
		sl.text = "   Scrub"
		_poses_row.add_child(sl)
		var a: OptionButton = OptionButton.new()
		var b2: OptionButton = OptionButton.new()
		for t: Variant in labels:
			a.add_item(str(t))
			b2.add_item(str(t))
		a.select(maxi(0, all.find(_scrub_a)))
		b2.select(maxi(0, all.find(_scrub_b)) if _scrub_b != &"" else mini(1, all.size() - 1))
		_scrub_b = all[b2.selected]
		a.item_selected.connect(func(i: int) -> void: _scrub_a = all[i])
		b2.item_selected.connect(func(i: int) -> void: _scrub_b = all[i])
		_poses_row.add_child(a)
		var k: HSlider = HSlider.new()
		k.min_value = 0.0
		k.max_value = 1.0
		k.step = 0.01
		k.value = _scrub_k
		k.custom_minimum_size.x = 120
		k.value_changed.connect(func(v: float) -> void:
			_scrub_k = v
			_scrub = true)
		_poses_row.add_child(k)
		_poses_row.add_child(b2)


func _fill_sets(root: Rig) -> void:
	for c: Node in _sets_row.get_children():
		c.queue_free()
	if root.sets.is_empty():
		return
	var l: Label = Label.new()
	l.text = "Sets"
	_sets_row.add_child(l)
	for s: RigSet in root.sets:
		if s == null:
			continue
		var name_l: Label = Label.new()
		name_l.text = String(s.name)
		_sets_row.add_child(name_l)
		var o: OptionButton = OptionButton.new()
		for opt: StringName in s.options:
			o.add_item(String(opt))
		var cur: StringName = _options.get(s.name, s.default)
		o.select(maxi(0, s.options.find(cur)))
		var set_name: StringName = s.name
		var opts: Array[StringName] = s.options
		o.item_selected.connect(func(i: int) -> void:
			_options[set_name] = opts[i]
			if _copy != null:
				_copy.set_option(set_name, opts[i]))
		_sets_row.add_child(o)
