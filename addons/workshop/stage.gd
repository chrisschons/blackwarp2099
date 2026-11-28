@tool
extends Control
## The Workshop's stage: a preview where real pieces (the same code as in the areas) are placed over
## a backdrop to test how objects and effects look and interact. A bench makes one, says which kind
## is its own (`primary`, e.g. the Warp bench's tears) and adds the stage's tools to its toolbar
## (fill_toolbar). Other kinds can be added from the Add menu to try against it.
##
## In the preview: click a piece to select it (its own kind's box in blue, others' in orange), drag
## to move it, drag the box's handles to resize it; Duplicate (Ctrl/Cmd+D), Delete (Del / Backspace).
## Drag empty space (or middle-drag) to pan, the wheel zooms at the cursor, Fit goes back to 100%.
## The backdrop is drawn inside the viewport, furthest back, so what reads the screen (halos, water,
## falls) bends it as in an area.
## The pieces, their sizes and places, the backdrop and the view are bench settings (under `prefix`),
## not saved in any look.

signal changed  ## pieces added, removed, moved or resized

const ART: String = "res://img/backdrops/art8.png"
const BACKDROPS: PackedStringArray = ["Light sky", "Dark sky", "Rail's art", "Checker"]
const SKIES: Array[Color] = [Color("#d9dbe0"), Color("#15131c")]
const CHECK_A: Color = Color("#8a8494")
const CHECK_B: Color = Color("#5d5868")
const CHECK: float = 16.0
const PRIMARY: Color = Color("#2fa8ff")  ## the bench's own kind's selection
const SECONDARY: Color = Color("#ff9a2e")  ## other kinds' selection
const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 4.0
const ZOOM_STEP: float = 1.1
const HANDLE: float = 7.0  ## a resize handle's half size, and how near an edge grabs it (preview px)
const MIN_SIZE: float = 4.0
const MAX_SIZE: float = 4000.0
const DUPLICATE_OFFSET: Vector2 = Vector2(40, 40)
const POKE: float = 6.0  ## a double-click's push on water (px per step)
const POKE_WIDTH: float = 40.0
## The kinds the Add menu offers, in its order: label, default size (w, h), and whether the top edge
## is fixed (falls hang from their lip, water's surface is its top: they resize from the sides and
## the bottom only). Every kind is centred across its position.
const KINDS: Dictionary = {
	"tear": { "label": "Warp", "size": Vector2(320, 320), "top_fixed": false },
	"oil": { "label": "Oil fall", "size": Vector2(60, 420), "top_fixed": true },
	"waterfall": { "label": "Waterfall", "size": Vector2(46, 225), "top_fixed": true },
	"water": { "label": "Water", "size": Vector2(600, 200), "top_fixed": true },
}
const FALL_LOOKS: Dictionary = {
	"oil": "res://content/falls/oil.tres",
	"waterfall": "res://content/falls/water.tres",
}

## The bench's own kind (blue; the first piece when there are none saved).
var primary: String = "tear"
## The bench's own kind's name in the Add menu ("" : the kind's label).
var primary_label: String = ""
## Looks to use instead of the default for a kind (the bench's open item: { "tear": its TearDef }).
var looks: Dictionary = {}
## Bench settings: their Dictionary and how to save it (set by the bench before it's in the tree).
var bench: Dictionary = {}
var save_bench: Callable = func() -> void: pass
## Bench setting names start with this ("tear_": tear_pieces, tear_zoom, tear_pan, tear_backdrop).
var prefix: String = "stage_"

var _art: Texture2D
var _vp: SubViewport
var _back: Node2D  ## the backdrop, drawn in the viewport (what reads the screen sees it)
var _root: Node2D  ## the world: zoom and pan are its scale and position
var _over: Control  ## the selection box, over the preview
var _pieces: Array[Node2D] = []
var _kind_of: Dictionary = {}  ## piece → kind id
var _back_pick: OptionButton
var _dup_btn: Button
var _del_btn: Button
var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO  ## the world origin's offset from the preview's centre (screen px)
var _selected: Node2D
## { what ("piece" / "pan" / "size"), from (screen), start (position, pan or size), side (size only:
## which edges, x and y each -1, 0 or 1) }
var _drag: Dictionary = {}


func _ready() -> void:
	custom_minimum_size = Vector2(0, 420)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK  # for Del and Ctrl/Cmd+D
	resized.connect(_shape)
	gui_input.connect(_on_input)
	tooltip_text = "Click a piece to select it, drag to move it, drag its box's handles to resize it. Ctrl/Cmd+D duplicates it, Del removes it, double-click water for waves. Drag empty space to pan, wheel to zoom. Pieces and view are bench only."
	_art = load(ART) as Texture2D if ResourceLoader.exists(ART) else null
	_zoom = clampf(float(_opt("zoom", 1.0)), ZOOM_MIN, ZOOM_MAX)
	_pan = _vec(_opt("pan", [0.0, 0.0]))
	var holder: SubViewportContainer = SubViewportContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.stretch = true
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	_vp = SubViewport.new()
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_vp)
	_back = Node2D.new()
	_back.draw.connect(_draw_back)
	# Furthest back, as an area's backdrop: a screen copy taken just under a piece's z (a halo over
	# a fall) must already hold the backdrop (at z 0 it was taken first: plain grey).
	_back.z_index = RenderingServer.CANVAS_ITEM_Z_MIN
	_vp.add_child(_back)
	_root = Node2D.new()
	_vp.add_child(_root)
	_over = Control.new()
	_over.set_anchors_preset(Control.PRESET_FULL_RECT)
	_over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_over.draw.connect(_draw_over)
	add_child(_over)
	_load_pieces()
	_shape()


func _opt(key: String, default: Variant) -> Variant:
	return bench.get(prefix + key, default)


func _put(key: String, value: Variant) -> void:
	bench[prefix + key] = value
	save_bench.call()


static func _vec(v: Variant) -> Vector2:
	if v is Array and (v as Array).size() == 2:
		return Vector2(float(v[0]), float(v[1]))
	return Vector2.ZERO


## The stage's tools: backdrop, Add, Duplicate, Delete, Fit. `button` makes a toolbar button
## (the workspace's _button: parent, text, icon, callable, tip).
func fill_toolbar(bar: HBoxContainer, button: Callable) -> void:
	_back_pick = OptionButton.new()
	for b: String in BACKDROPS:
		_back_pick.add_item(b)
	_back_pick.tooltip_text = "What the pieces are in front of"
	_back_pick.selected = clampi(int(_opt("backdrop", 2)), 0, BACKDROPS.size() - 1)
	_back_pick.item_selected.connect(func(i: int) -> void:
		_put("backdrop", i)
		_redraw())
	bar.add_child(_back_pick)
	var add: MenuButton = MenuButton.new()
	add.text = "Add"
	add.flat = false
	add.tooltip_text = "Add a piece in the middle of the view, to try against this one"
	var pop: PopupMenu = add.get_popup()
	# The bench's own kind first (by its own name when the bench gives one), then the rest.
	var order: PackedStringArray = [primary]
	for id: String in KINDS:
		if id != primary:
			order.append(id)
	for id: String in order:
		pop.add_item(primary_label if id == primary and primary_label != "" else str(KINDS[id].label))
		pop.set_item_metadata(pop.item_count - 1, id)
	pop.index_pressed.connect(func(i: int) -> void: add_new(str(pop.get_item_metadata(i))))
	bar.add_child(add)
	_dup_btn = button.call(bar, "Duplicate", "", duplicate_selected, "Copy the selected piece (Ctrl/Cmd+D)")
	_del_btn = button.call(bar, "Delete", "", delete_selected, "Remove the selected piece (Del)")
	button.call(bar, "Fit", "fit", fit, "Zoom 100%, centred (wheel: zoom, drag empty space: pan)")
	_say_selection()
	_redraw()


# ---------------- the pieces ----------------

func pieces_of(kind: String) -> Array[Node2D]:
	var out: Array[Node2D] = []
	for n: Node2D in _pieces:
		if is_instance_valid(n) and _kind_of.get(n, "") == kind:
			out.append(n)
	return out


## The saved pieces; with none saved, one of the bench's own kind in the middle.
func _load_pieces() -> void:
	var saved: Variant = _opt("pieces", null)
	var top: float = -(KINDS[primary].size as Vector2).y * 0.5 if KINDS[primary].top_fixed else 0.0
	var list: Array = saved if saved is Array else [{ "kind": primary, "x": 0.0, "y": top }]
	for d: Variant in list:
		if d is Dictionary and KINDS.has(str((d as Dictionary).get("kind", ""))):
			_add(d)
	_link()


func _save_pieces() -> void:
	var list: Array = []
	for n: Node2D in _pieces:
		var s: Vector2 = _piece_size(n)
		list.append({ "kind": _kind_of[n], "x": n.position.x, "y": n.position.y, "w": s.x, "h": s.y })
	_put("pieces", list)


## A piece from its saved form { kind, x, y, w, h }. Tears go in front of everything else (their
## halos bend what's behind them).
func _add(d: Dictionary) -> Node2D:
	var kind: String = str(d.get("kind", primary))
	var def_size: Vector2 = KINDS[kind].size
	var n: Node2D = _make(kind)
	_root.add_child(n)
	if not n is Tear:
		_root.move_child(n, 0)
	n.position = Vector2(float(d.get("x", 0.0)), float(d.get("y", 0.0)))
	_kind_of[n] = kind
	_pieces.append(n)
	_set_piece_size(n, Vector2(float(d.get("w", def_size.x)), float(d.get("h", def_size.y))))
	_wake(n)
	return n


## The editor turns a tear's and water's processing off (they draw at rest there); the stage wants
## them running: a tear's spin, bursts and cuts, water's springs (double-click it for waves).
static func _wake(n: Node2D) -> void:
	if n is Tear:
		n.set_process(true)
	elif n is Water:
		n.set_process(true)
		n.set_physics_process(true)


func _make(kind: String) -> Node2D:
	match kind:
		"tear":
			var t: Tear = Tear.new()
			if looks.has("tear"):
				t.def = looks["tear"]
			t.debug_key = KEY_NONE
			return t
		"oil", "waterfall":
			var f: Waterfall = Waterfall.new()
			f.find_bottom = false
			f.detail = Waterfall.Detail.FULL
			var p: String = FALL_LOOKS[kind]
			f.look = looks[kind] if looks.get(kind) is FallDef else (load(p) as FallDef if ResourceLoader.exists(p) else null)
			return f
		_:
			var w: Water = Water.new()
			if looks.get("water") is WaterFeelDef:
				w.feel = looks["water"]
			return w


## A new piece of `kind` in the middle of the view, selected.
func add_new(kind: String) -> void:
	var at: Vector2 = -_pan / _zoom
	var d: Dictionary = { "kind": kind, "x": at.x, "y": at.y }
	if KINDS[kind].top_fixed:
		d.y = at.y - (KINDS[kind].size as Vector2).y * 0.5
	_select(_add(d))
	_after_change()


func duplicate_selected() -> void:
	if not is_instance_valid(_selected):
		return
	var s: Vector2 = _piece_size(_selected)
	var p: Vector2 = _selected.position + DUPLICATE_OFFSET
	_select(_add({ "kind": _kind_of[_selected], "x": p.x, "y": p.y, "w": s.x, "h": s.y }))
	_after_change()


func delete_selected() -> void:
	if not is_instance_valid(_selected):
		return
	_pieces.erase(_selected)
	_kind_of.erase(_selected)
	_selected.queue_free()
	_select(null)
	_after_change()


## Make every piece of `kind` again, in the same places and sizes (their clocks from the start).
func remake(kind: String) -> void:
	var was: int = _pieces.find(_selected)
	for i: int in _pieces.size():
		var old: Node2D = _pieces[i]
		if _kind_of.get(old, "") != kind:
			continue
		var s: Vector2 = _piece_size(old)
		var fresh: Node2D = _make(kind)
		_root.add_child(fresh)
		_root.move_child(fresh, old.get_index())
		fresh.position = old.position
		_kind_of.erase(old)
		_kind_of[fresh] = kind
		_pieces[i] = fresh
		_set_piece_size(fresh, s)
		_wake(fresh)
		old.queue_free()
	_select(_pieces[was] if was >= 0 else null)
	_after_change()


func _after_change() -> void:
	_link()
	_save_pieces()
	_redraw()
	changed.emit()


## Every tear's halo cuts every fall and water here, as in an area (there's no area to list them).
func _link() -> void:
	var cut: Array[Node2D] = []
	for n: Node2D in _pieces:
		if n is Waterfall or n is Water:
			cut.append(n)
	for t: Node2D in pieces_of("tear"):
		(t as Tear).cut_pieces = cut


# ---------------- sizes and boxes ----------------

## The piece's box in its own space.
func _rect_of(n: Node2D) -> Rect2:
	if n is Waterfall:
		return (n as Waterfall).edit_rect()
	if n is Water:
		return (n as Water).edit_rect()
	return (n as Tear).occlusion_rect()


func _screen_rect(n: Node2D) -> Rect2:
	var r: Rect2 = _rect_of(n)
	return Rect2(_root.position + (n.position + r.position) * _zoom, r.size * _zoom)


## Tear: its rect. Fall: width at the lip and length. Water: width and depth.
func _piece_size(n: Node2D) -> Vector2:
	if n is Waterfall:
		return Vector2((n as Waterfall).width, (n as Waterfall).length)
	if n is Water:
		var w: Water = n as Water
		return Vector2(w.right - w.left, w.depth)
	return (n as Tear).size


func _set_piece_size(n: Node2D, s: Vector2) -> void:
	s = s.clamp(Vector2(MIN_SIZE, MIN_SIZE), Vector2(MAX_SIZE, MAX_SIZE))
	if n is Waterfall:
		(n as Waterfall).width = s.x
		(n as Waterfall).length = s.y
	elif n is Water:
		var w: Water = n as Water
		w.left = -s.x * 0.5
		w.right = s.x * 0.5
		w.depth = s.y
	else:
		(n as Tear).size = s


func _top_fixed(n: Node2D) -> bool:
	return bool(KINDS[_kind_of.get(n, primary)].top_fixed)


## Resize from `start` by the drag `d` (world px) on edges `side`. Centred across, so a side edge
## moves by d and the other with it; up and down too, unless the top is fixed (then only the bottom).
func _resize(n: Node2D, start: Vector2, side: Vector2i, d: Vector2) -> void:
	var s: Vector2 = start
	if side.x != 0:
		s.x = start.x + 2.0 * d.x * side.x
	if side.y != 0:
		s.y = start.y + (1.0 if _top_fixed(n) else 2.0) * d.y * side.y
	_set_piece_size(n, s)


# ---------------- the view: select, move, resize, pan, zoom ----------------

func _on_input(e: InputEvent) -> void:
	var k: InputEventKey = e as InputEventKey
	if k != null and k.pressed and not k.echo:
		if k.keycode == KEY_DELETE or k.keycode == KEY_BACKSPACE:
			delete_selected()
			accept_event()
		elif k.keycode == KEY_D and (k.ctrl_pressed or k.meta_pressed):
			duplicate_selected()
			accept_event()
		return
	var mb: InputEventMouseButton = e as InputEventMouseButton
	if mb != null:
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_zoom_at(mb.position, ZOOM_STEP if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / ZOOM_STEP)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click:
			# Double-click water: a push where you clicked (waves to judge its feel by).
			var hit: Node2D = _pick(mb.position)
			if hit is Water:
				var local: Vector2 = (mb.position - _root.position) / _zoom - hit.position
				(hit as Water).disturb(local.x, POKE_WIDTH, POKE)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			grab_focus()
			var side: Vector2i = _handle_at(mb.position)
			if side != Vector2i.ZERO:
				_drag = { "what": "size", "from": mb.position, "start": _piece_size(_selected), "side": side }
				accept_event()
				return
			_select(_pick(mb.position))
			if _selected != null:
				_drag = { "what": "piece", "from": mb.position, "start": _selected.position }
			else:
				_drag = { "what": "pan", "from": mb.position, "start": _pan }
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed:
			_drag = { "what": "pan", "from": mb.position, "start": _pan }
			accept_event()
		elif not mb.pressed and not _drag.is_empty():
			_end_drag()
		return
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mm != null and _drag.is_empty():
		mouse_default_cursor_shape = _cursor_for(_handle_at(mm.position))
		return
	if mm != null:
		var d: Vector2 = mm.position - (_drag.from as Vector2)
		if _drag.what == "size" and is_instance_valid(_selected):
			_resize(_selected, _drag.start as Vector2, _drag.side as Vector2i, d / _zoom)
		elif _drag.what == "piece" and is_instance_valid(_selected):
			_selected.position = (_drag.start as Vector2) + d / _zoom
		else:
			_pan = (_drag.start as Vector2) + d
			_root.position = size * 0.5 + _pan
		_redraw()
		accept_event()


func _end_drag() -> void:
	if _drag.what == "pan":
		_put("pan", [_pan.x, _pan.y])
	else:
		_save_pieces()
		changed.emit()
	_drag = {}


func _zoom_at(at: Vector2, k: float) -> void:
	var z: float = clampf(_zoom * k, ZOOM_MIN, ZOOM_MAX)
	if is_equal_approx(z, _zoom):
		return
	var c: Vector2 = size * 0.5
	_pan = at - c - (at - c - _pan) * (z / _zoom)
	_zoom = z
	_put("zoom", _zoom)
	_put("pan", [_pan.x, _pan.y])
	_shape()


func fit() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	_put("zoom", _zoom)
	_put("pan", [0.0, 0.0])
	_shape()


## The piece under `at` (preview px): when several are, the smallest (a narrow fall inside a tear's
## big rect stays easy to grab), then the one drawn on top.
func _pick(at: Vector2) -> Node2D:
	var world: Vector2 = (at - _root.position) / _zoom
	var best: Node2D = null
	var best_area: float = INF
	var best_index: int = -1
	for n: Node2D in _pieces:
		if not is_instance_valid(n):
			continue
		var r: Rect2 = _rect_of(n)
		if not r.has_point(world - n.position):
			continue
		var a: float = r.get_area()
		if a < best_area or (is_equal_approx(a, best_area) and n.get_index() > best_index):
			best = n
			best_area = a
			best_index = n.get_index()
	return best


## Which edges of the selected piece's box are under `at` (x, y each -1, 0 or 1; ZERO: none).
## No top handle where the top is fixed.
func _handle_at(at: Vector2) -> Vector2i:
	if not is_instance_valid(_selected) or _root == null:
		return Vector2i.ZERO
	var r: Rect2 = _screen_rect(_selected)
	if not r.grow(HANDLE).has_point(at):
		return Vector2i.ZERO
	var side: Vector2i = Vector2i.ZERO
	if absf(at.x - r.position.x) <= HANDLE:
		side.x = -1
	elif absf(at.x - r.end.x) <= HANDLE:
		side.x = 1
	if absf(at.y - r.end.y) <= HANDLE:
		side.y = 1
	elif absf(at.y - r.position.y) <= HANDLE and not _top_fixed(_selected):
		side.y = -1
	return side


static func _cursor_for(side: Vector2i) -> Control.CursorShape:
	if side == Vector2i.ZERO:
		return Control.CURSOR_ARROW
	if side.x == 0:
		return Control.CURSOR_VSIZE
	if side.y == 0:
		return Control.CURSOR_HSIZE
	return Control.CURSOR_FDIAGSIZE if side.x == side.y else Control.CURSOR_BDIAGSIZE


func _select(n: Node2D) -> void:
	_selected = n
	_say_selection()
	_redraw()


func _say_selection() -> void:
	var none: bool = not is_instance_valid(_selected)
	if _dup_btn != null:
		_dup_btn.disabled = none
	if _del_btn != null:
		_del_btn.disabled = none


func _shape() -> void:
	if _root == null:
		return
	_root.scale = Vector2(_zoom, _zoom)
	_root.position = size * 0.5 + _pan
	_redraw()


func _redraw() -> void:
	if _back != null:
		_back.queue_redraw()
	if _over != null:
		_over.queue_redraw()


func _draw_over() -> void:
	if not is_instance_valid(_selected) or _root == null:
		return
	var c: Color = PRIMARY if _kind_of.get(_selected, "") == primary else SECONDARY
	var r: Rect2 = _screen_rect(_selected)
	_over.draw_rect(r, c, false, 1.5)
	# The handles: corners and edge middles (none along a fixed top).
	var fixed: bool = _top_fixed(_selected)
	for y: float in [0.0, 0.5, 1.0]:
		for x: float in [0.0, 0.5, 1.0]:
			if (x == 0.5 and y == 0.5) or (y == 0.0 and fixed):
				continue
			var p: Vector2 = r.position + r.size * Vector2(x, y)
			_over.draw_rect(Rect2(p - Vector2(HANDLE, HANDLE) * 0.6, Vector2(HANDLE, HANDLE) * 1.2), c)


func _draw_back() -> void:
	var s: Vector2 = size
	var b: int = _back_pick.selected if _back_pick != null else clampi(int(_opt("backdrop", 2)), 0, 3)
	_back.draw_rect(Rect2(Vector2.ZERO, s), SKIES[clampi(b, 0, 1)])
	if b == 2 and _art != null:
		# Cover the view, keeping the art's aspect.
		var ts: Vector2 = _art.get_size()
		var k: float = maxf(s.x / ts.x, s.y / ts.y)
		_back.draw_texture_rect(_art, Rect2((s - ts * k) * 0.5, ts * k), false)
	elif b == 3:
		_back.draw_rect(Rect2(Vector2.ZERO, s), CHECK_B)
		for iy: int in ceili(s.y / CHECK):
			for ix: int in ceili(s.x / CHECK):
				if (ix + iy) % 2 == 0:
					_back.draw_rect(Rect2(ix * CHECK, iy * CHECK, CHECK, CHECK), CHECK_A)
