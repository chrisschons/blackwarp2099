@tool
extends EditorPlugin
## One select tool for the 2D view, instead of switching between Godot's Select, Move, Rotate and
## Scale modes. Select a Node2D (or several) and a box shows around it:
## - drag inside the box to move (Shift: lock to one axis); a click inside without dragging selects
##   the smallest thing under the mouse, so things inside a big selected node stay easy to pick
## - drag a corner or an edge to resize (Shift: keep the aspect, Alt: from the middle)
## - drag the knob above the top to rotate about the box's middle in 1° steps (Shift: 15° steps,
##   Alt: about the node's origin)
## - Esc or a right click while dragging puts everything back
## Resizing a piece with a `size` (Vector2, a box from its origin: Exit, ZoomZone, Area) changes its
## size; Water, Waterfall and Tear change their own fields (resize_to: they never scale); anything
## else is scaled. A node with no box of its own (a Marker2D, a group with nothing
## drawn) gets a small box at its origin, and can be moved and rotated but not resized. Clicks
## outside the box, and Shift / Ctrl / Alt clicks inside it, go to Godot as usual (selecting, box
## select, adding to the selection). Locked nodes (Godot's lock) get no box; the edited scene's root
## can't be moved by dragging inside its box (it covers everything), only resized from its handles.
## Turn it off with the Box button in the 2D toolbar.

const BoxMath: Script = preload("res://addons/select_box/box_math.gd")

## Handle squares, half size (px).
const HANDLE: float = 4.5
## How close the mouse must be to a corner (px).
const HIT_CORNER: float = 10.0
## How close the mouse must be to an edge (px).
const HIT_EDGE: float = 5.0
## The rotate knob: how far above the top edge, its radius and its hit radius (px).
const KNOB_GAP: float = 34.0
const KNOB_R: float = 9.0
const HIT_KNOB: float = 15.0
## Edges shorter than this on screen get no middle handle (px).
const EDGE_HANDLE_MIN: float = 28.0
## A press inside the box becomes a move past this far (px); less is a click (selects).
const DRAG_START: float = 4.0
## The box for a node with nothing drawn: this many px each way from its origin.
const BARE: float = 10.0
## Rotate steps: 1° normally, 15° with Shift.
const TURN_FINE: float = PI / 180.0
const TURN_STEP: float = PI / 12.0
## Most nodes looked at when a node's box is built from its children's.
const CHILD_LIMIT: int = 400

enum Op { NONE, PENDING, MOVE, SCALE, ROTATE }

var _on: bool = true
var _button: Button
var _overlay: Control

var _op: Op = Op.NONE
var _hx: int = 0
var _hy: int = 0
var _press: Vector2
var _frame: Transform2D
var _rect: Rect2
var _pivot: Vector2
var _angle0: float = 0.0
var _turn: float = 0.0
var _start_rotation: float = 0.0
## One per dragged node: node, transform (local, at the press), global, canvas (global to screen),
## sized (resizing changes `size`), size.
var _items: Array[Dictionary] = []
## The handle under the mouse: { kind, hx, hy } (kind "" for none).
var _hover: Dictionary = { "kind": "" }
## Whether the cursor shape is ours (so it goes back to the arrow off the handles).
var _cursor_set: bool = false
## Over the 2D view: catches clicks with nothing selected (_hook_view).
var _catch: Control


func _enter_tree() -> void:
	_button = Button.new()
	_button.toggle_mode = true
	_button.button_pressed = _on
	_button.flat = true
	_button.text = "Box"
	_button.tooltip_text = "Select box: drag inside to move, the handles to resize, the knob on top to rotate.\nShift: axis / aspect / 15° steps. Alt: from the middle / about the origin. Esc: cancel."
	_button.toggled.connect(_on_toggled)
	add_control_to_container(CONTAINER_CANVAS_EDITOR_MENU, _button)
	_hook_view.call_deferred()
	EditorInterface.get_selection().selection_changed.connect(_on_selection_changed)


func _exit_tree() -> void:
	if is_instance_valid(_catch):
		_catch.queue_free()
	_catch = null
	if _op != Op.NONE:
		_cancel()
	var sel: EditorSelection = EditorInterface.get_selection()
	if sel.selection_changed.is_connected(_on_selection_changed):
		sel.selection_changed.disconnect(_on_selection_changed)
	if _button != null:
		remove_control_from_container(CONTAINER_CANVAS_EDITOR_MENU, _button)
		_button.queue_free()
		_button = null


## Godot forwards 2D view input to a plugin only while something it handles is selected, so with
## nothing selected a click on a Water went straight to Godot's select (which can't pick it). So a
## see-through control lies over the 2D view (under its rulers and scroll bars): while nothing is
## selected it sees clicks first, takes the ones that pick a piece and passes the rest on.
func _hook_view() -> void:
	var vp: Viewport = EditorInterface.get_editor_viewport_2d()
	if vp == null or vp.get_parent() == null:
		return
	var view: Control = _find_view(vp.get_parent().get_parent())
	if view == null:
		push_warning("select box: no 2D view found; clicks with nothing selected go to Godot")
		return
	_catch = Control.new()
	_catch.name = "SelectBoxCatch"
	_catch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_catch.gui_input.connect(_on_catch_input)
	view.add_child(_catch)
	view.move_child(_catch, 0)
	_update_catch()


## The canvas editor's view control (its gui_input goes to CanvasItemEditor::_gui_input_viewport).
static func _find_view(n: Node) -> Control:
	if n == null:
		return null
	for c: Node in n.get_children():
		if c is Control:
			if c.get_class() == "CanvasItemEditorViewport":
				return c as Control
			for con: Dictionary in (c as Control).gui_input.get_connections():
				if str(con.callable).ends_with("CanvasItemEditor::_gui_input_viewport"):
					return c as Control
		var deeper: Control = _find_view(c)
		if deeper != null:
			return deeper
	return null


## Catch clicks only while on with nothing selected (else _forward_canvas_gui_input gets them).
func _update_catch() -> void:
	if _catch == null:
		return
	var catching: bool = _on and _targets().is_empty()
	_catch.mouse_filter = Control.MOUSE_FILTER_PASS if catching else Control.MOUSE_FILTER_IGNORE


func _on_catch_input(event: InputEvent) -> void:
	var view: Control = _catch.get_parent() as Control
	if view != null:
		_catch.mouse_default_cursor_shape = view.mouse_default_cursor_shape  # keep Godot's cursor
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT or not mb.pressed:
		return
	if not _on or _op != Op.NONE or not _targets().is_empty() or Input.is_key_pressed(KEY_SPACE):
		return
	if _pick_piece(mb):
		_catch.accept_event()


func _handles(object: Object) -> bool:
	return object is Node2D or (object != null and object.get_class() == "MultiNodeEdit")


func _on_toggled(on: bool) -> void:
	_on = on
	_update_catch()
	if not on and _op != Op.NONE:
		_cancel()
	update_overlays()


func _on_selection_changed() -> void:
	_update_catch()
	_hover = { "kind": "" }
	update_overlays()


# --- what's selected and where its box is ------------------------------------------------------

func _targets() -> Array[Node2D]:
	var out: Array[Node2D] = []
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null:
		return out
	# get_top_selected_nodes() can lag a frame behind a new selection, so: the selected nodes
	# with no selected ancestor
	var picked: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	for n: Node in picked:
		var covered: bool = false
		for o: Node in picked:
			if o != n and o.is_ancestor_of(n):
				covered = true
				break
		if not covered and n is Node2D and n.is_inside_tree() and (n == root or root.is_ancestor_of(n)) \
				and not n.get_meta(&"_edit_lock_", false):
			out.append(n as Node2D)
	return out


func _screen_xf(n: Node2D) -> Transform2D:
	return EditorInterface.get_editor_viewport_2d().global_canvas_transform \
		* n.get_global_transform_with_canvas()


## Whether resizing this node changes its `size` (a Vector2 box from its origin) instead of scaling.
static func _sized(n: Node) -> bool:
	return n.get(&"size") is Vector2 and not n.has_method(&"edit_rect")


## The node's own box in its local space (an empty Rect2 when it draws nothing we know of).
static func _own_rect(n: Node) -> Rect2:
	if n.has_method(&"edit_rect"):  # (a piece that draws through internal children: Water, Waterfall, Tear)
		return n.call(&"edit_rect")
	if _sized(n):
		return Rect2(Vector2.ZERO, n.get(&"size")).abs()
	if n is Sprite2D:
		return (n as Sprite2D).get_rect() if (n as Sprite2D).texture != null else Rect2()
	if n is AnimatedSprite2D:
		var a: AnimatedSprite2D = n
		var sf: SpriteFrames = a.sprite_frames
		if sf != null and sf.has_animation(a.animation) and sf.get_frame_count(a.animation) > 0:
			var t: Texture2D = sf.get_frame_texture(a.animation, clampi(a.frame, 0, sf.get_frame_count(a.animation) - 1))
			if t != null:
				var s: Vector2 = t.get_size()
				return Rect2(a.offset - (s * 0.5 if a.centered else Vector2.ZERO), s)
		return Rect2()
	if n is Polygon2D:
		var r: Rect2 = BoxMath.points_rect((n as Polygon2D).polygon)
		return Rect2(r.position + (n as Polygon2D).offset, r.size)
	if n is CollisionPolygon2D:
		return BoxMath.points_rect((n as CollisionPolygon2D).polygon)
	if n is Line2D:
		var pts: PackedVector2Array = (n as Line2D).points
		return BoxMath.points_rect(pts).grow((n as Line2D).width * 0.5) if pts.size() > 0 else Rect2()
	if n is CollisionShape2D:
		var sh: Shape2D = (n as CollisionShape2D).shape
		return sh.get_rect() if sh != null else Rect2()
	if n is PointLight2D:
		var l: PointLight2D = n
		if l.texture != null:
			var s: Vector2 = l.texture.get_size() * l.texture_scale
			return Rect2(l.offset - s * 0.5, s)
	return Rect2()


## The node's box in its local space: its own, else the bounds of everything under it.
func _local_rect(n: Node2D) -> Rect2:
	var own: Rect2 = _own_rect(n)
	if own.has_area():
		return own
	var pts: PackedVector2Array = PackedVector2Array()
	var budget: Array[int] = [CHILD_LIMIT]
	_gather(n, Transform2D.IDENTITY, pts, budget)
	return BoxMath.points_rect(pts)


func _gather(n: Node, xf: Transform2D, pts: PackedVector2Array, budget: Array[int]) -> void:
	for c: Node in n.get_children():
		if budget[0] <= 0:
			return
		budget[0] -= 1
		if not c is Node2D:
			continue
		var cxf: Transform2D = xf * (c as Node2D).transform
		var r: Rect2 = _own_rect(c)
		if r.has_area():
			for p: Vector2 in BoxMath.corners(r):
				pts.append(cxf * p)
		_gather(c, cxf, pts, budget)


## One node's box: { frame (box space to screen), rect, bare (nothing drawn: a small box) }.
func _node_box(n: Node2D) -> Dictionary:
	var xf: Transform2D = _screen_xf(n)
	var r: Rect2 = _local_rect(n)
	var screen_size: Vector2 = Vector2(xf.x.length() * r.size.x, xf.y.length() * r.size.y)
	if not r.has_area() or absf(xf.determinant()) < 1e-9 or (screen_size.x < 2.0 and screen_size.y < 2.0):
		return { "frame": Transform2D(xf.get_rotation(), xf.origin),
			"rect": Rect2(-BARE, -BARE, BARE * 2.0, BARE * 2.0), "bare": true }
	return { "frame": xf, "rect": r, "bare": false }


## The selection's box: one node's own (turning with it), or the screen bounds of several.
## { frame, rect, scalable, boxes (each node's, for drawing) }.
func _box(nodes: Array[Node2D]) -> Dictionary:
	if nodes.size() == 1:
		var b: Dictionary = _node_box(nodes[0])
		return { "frame": b.frame, "rect": b.rect, "scalable": not b.bare, "boxes": [] }
	var pts: PackedVector2Array = PackedVector2Array()
	var boxes: Array = []
	for n: Node2D in nodes:
		var b: Dictionary = _node_box(n)
		boxes.append(b)
		for c: Vector2 in BoxMath.corners(b.rect):
			pts.append((b.frame as Transform2D) * c)
	return { "frame": Transform2D.IDENTITY, "rect": BoxMath.points_rect(pts), "scalable": true,
		"boxes": boxes }


func _handles_list(box: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]
	var f: Transform2D = box.frame
	var r: Rect2 = box.rect
	var w: float = (f * r.position).distance_to(f * Vector2(r.end.x, r.position.y))
	var h: float = (f * r.position).distance_to(f * Vector2(r.position.x, r.end.y))
	if w >= EDGE_HANDLE_MIN:
		out.append_array([Vector2i(0, -1), Vector2i(0, 1)])
	if h >= EDGE_HANDLE_MIN:
		out.append_array([Vector2i(-1, 0), Vector2i(1, 0)])
	return out


## What's under p: { kind ("rotate", "scale", "move" or ""), hx, hy }.
func _hit(p: Vector2, box: Dictionary) -> Dictionary:
	var f: Transform2D = box.frame
	var r: Rect2 = box.rect
	var k: PackedVector2Array = BoxMath.knob(f, r, KNOB_GAP)
	if p.distance_to(k[1]) <= HIT_KNOB:
		return { "kind": "rotate", "hx": 0, "hy": 0 }
	if box.scalable:
		var best: float = HIT_CORNER
		var found: Vector2i = Vector2i(2, 2)
		for h: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
			var d: float = p.distance_to(f * BoxMath.handle_point(r, h.x, h.y))
			if d <= best:
				best = d
				found = h
		if found.x != 2:
			return { "kind": "scale", "hx": found.x, "hy": found.y }
		for h: Vector2i in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var a: Vector2 = f * BoxMath.handle_point(r, h.x if h.x != 0 else -1, h.y if h.y != 0 else -1)
			var b: Vector2 = f * BoxMath.handle_point(r, h.x if h.x != 0 else 1, h.y if h.y != 0 else 1)
			if BoxMath.segment_distance(p, a, b) <= HIT_EDGE:
				return { "kind": "scale", "hx": h.x, "hy": h.y }
	if absf(f.determinant()) > 1e-9 and r.has_point(f.affine_inverse() * p):
		return { "kind": "move", "hx": 0, "hy": 0 }
	return { "kind": "", "hx": 0, "hy": 0 }


# --- drawing -----------------------------------------------------------------------------------

func _draw_camera_cutoffs(overlay: Control) -> void:
	var selected: Array[Node] = EditorInterface.get_selection().get_selected_nodes()
	if selected.size() != 1 or not selected[0] is CanvasItem:
		return
	var item: CanvasItem = selected[0]
	var ancestor: Node = item.get_parent()
	while ancestor != null and not ancestor is DepthLayer and not ancestor is Area:
		ancestor = ancestor.get_parent()
	var layer: DepthLayer = ancestor as DepthLayer
	if layer == null:
		return
	var area: Area = Area.current(layer)
	if area == null:
		return

	var view: float = area.view * Tune.DEFAULT_VIEW_SCALE
	if view <= 0.0:
		return

	# Project each cutoff with the camera framed against that edge of the level.
	var edge_offset: float = view / 2.0 * (1.0 / layer.scale_for(view) - 1.0)
	var to_overlay: Transform2D = _screen_xf(area)
	for y: float in [-edge_offset, area.size.y + edge_offset]:
		var screen_y: float = (to_overlay * Vector2(0.0, y)).y
		overlay.draw_line(Vector2(0.0, screen_y), Vector2(overlay.size.x, screen_y), Color.YELLOW, 1.0)


func _forward_canvas_draw_over_viewport(overlay: Control) -> void:
	_overlay = overlay
	_draw_camera_cutoffs(overlay)
	if not _on:
		return
	var nodes: Array[Node2D] = _targets()
	if nodes.is_empty():
		return
	var theme: Theme = EditorInterface.get_editor_theme()
	var accent: Color = theme.get_color(&"accent_color", &"Editor")
	var fill: Color = Color(1, 1, 1)
	var box: Dictionary = _box(nodes)
	var f: Transform2D = box.frame
	var r: Rect2 = box.rect

	for b: Dictionary in box.boxes:  # each node's own, faint, when several are selected
		_outline(overlay, b.frame, b.rect, Color(accent, 0.45), 1.0)
	_outline(overlay, f, r, accent, 1.5)

	var k: PackedVector2Array = BoxMath.knob(f, r, KNOB_GAP)
	var hot: bool = _hover.kind == "rotate" or _op == Op.ROTATE
	overlay.draw_line(k[0], k[1], accent, 2.0, true)
	overlay.draw_circle(k[1], KNOB_R + (2.0 if hot else 0.0), accent if hot else fill)
	overlay.draw_arc(k[1], KNOB_R + (2.0 if hot else 0.0), 0.0, TAU, 32, accent, 2.0, true)

	if box.scalable:
		for h: Vector2i in _handles_list(box):
			var c: Vector2 = f * BoxMath.handle_point(r, h.x, h.y)
			var on: bool = (_hover.kind == "scale" and _hover.hx == h.x and _hover.hy == h.y) \
				or (_op == Op.SCALE and _hx == h.x and _hy == h.y)
			var sq: Rect2 = Rect2(c - Vector2(HANDLE, HANDLE), Vector2(HANDLE, HANDLE) * 2.0)
			overlay.draw_rect(sq, accent if on else fill, true)
			overlay.draw_rect(sq, accent, false, 1.5)

	var font: Font = theme.get_font(&"main", &"EditorFonts")
	var fsize: int = theme.get_font_size(&"main_size", &"EditorFonts")
	if _op == Op.ROTATE:
		overlay.draw_circle(_pivot, 3.0, accent)
		var deg: float = rad_to_deg(_turn) if nodes.size() > 1 \
			else rad_to_deg(nodes[0].global_rotation)
		_label(overlay, font, fsize, k[1] + Vector2(12, -8), "%d°" % roundi(deg), accent)
	elif _op == Op.SCALE and nodes.size() == 1:
		var n: Node2D = nodes[0]
		var text: String
		if _items.size() == 1 and _items[0].sized:
			var s: Vector2 = n.get(&"size")
			text = "%d × %d" % [roundi(s.x), roundi(s.y)]
		else:
			text = "×%.2f, ×%.2f" % [n.scale.x, n.scale.y]
		_label(overlay, font, fsize, f * BoxMath.handle_point(r, 1, 1) + Vector2(10, 18), text, accent)


func _outline(overlay: Control, f: Transform2D, r: Rect2, color: Color, width: float) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for c: Vector2 in BoxMath.corners(r):
		pts.append(f * c)
	pts.append(pts[0])
	overlay.draw_polyline(pts, color, width, true)


func _label(overlay: Control, font: Font, size: int, at: Vector2, text: String, color: Color) -> void:
	var w: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	overlay.draw_rect(Rect2(at - Vector2(4, size + 1), w + Vector2(8, 8)), Color(0, 0, 0, 0.7), true)
	overlay.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


# --- input -------------------------------------------------------------------------------------

func _forward_canvas_gui_input(event: InputEvent) -> bool:
	if not _on:
		return false

	if event is InputEventKey:
		var key: InputEventKey = event
		if key.pressed and key.keycode == KEY_ESCAPE and _op != Op.NONE:
			_cancel()
			return true
		if _op == Op.MOVE or _op == Op.SCALE or _op == Op.ROTATE:
			return false  # Shift / Alt changes show on the next mouse move
		return false

	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed and _op != Op.NONE:
			_cancel()
			return true
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			return _press_at(mb)
		if _op != Op.NONE:
			_release(mb.position)
			return true
		return false

	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _op != Op.NONE:
			_drag(mm)
			update_overlays()
			return true
		return _hover_at(mm.position)

	return false


func _press_at(mb: InputEventMouseButton) -> bool:
	if Input.is_key_pressed(KEY_SPACE):  # panning
		return false
	var nodes: Array[Node2D] = _targets()
	if nodes.is_empty():
		return _pick_piece(mb)
	var box: Dictionary = _box(nodes)
	var h: Dictionary = _hit(mb.position, box)
	if h.kind == "":
		return _pick_piece(mb)
	if h.kind == "move":
		if mb.shift_pressed or mb.ctrl_pressed or mb.meta_pressed or mb.alt_pressed or mb.double_click:
			return false
		if nodes.size() == 1 and nodes[0] == EditorInterface.get_edited_scene_root():
			return false
	_begin(h, nodes, box, mb)
	return true


func _hover_at(p: Vector2) -> bool:
	var nodes: Array[Node2D] = _targets()
	var h: Dictionary = { "kind": "" }
	if not nodes.is_empty():
		h = _hit(p, _box(nodes))
	if h.kind != _hover.kind or h.get("hx", 0) != _hover.get("hx", 0) or h.get("hy", 0) != _hover.get("hy", 0):
		_hover = h
		update_overlays()
	if _overlay == null:
		return false
	var was_ours: bool = _overlay.mouse_default_cursor_shape != Control.CURSOR_ARROW and _cursor_set
	_cursor_set = h.kind == "rotate" or h.kind == "scale"
	if not _cursor_set and was_ours:
		_overlay.mouse_default_cursor_shape = Control.CURSOR_ARROW
	match h.kind:
		"rotate":
			_overlay.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			return true
		"scale":
			_overlay.mouse_default_cursor_shape = _resize_cursor(_box(nodes), h.hx, h.hy)
			return true
	return false


## The resize cursor that matches the handle's direction on screen.
func _resize_cursor(box: Dictionary, hx: int, hy: int) -> Control.CursorShape:
	var f: Transform2D = box.frame
	var r: Rect2 = box.rect
	var d: Vector2 = f * BoxMath.handle_point(r, hx, hy) - f * r.get_center()
	var a: float = fposmod(rad_to_deg(d.angle()), 180.0)  # 0: sideways, 90: up/down
	if a < 22.5 or a >= 157.5:
		return Control.CURSOR_HSIZE
	if a < 67.5:
		return Control.CURSOR_FDIAGSIZE  # down-right / up-left
	if a < 112.5:
		return Control.CURSOR_VSIZE
	return Control.CURSOR_BDIAGSIZE


func _begin(h: Dictionary, nodes: Array[Node2D], box: Dictionary, mb: InputEventMouseButton) -> void:
	_press = mb.position
	_frame = box.frame
	_rect = box.rect
	_items.clear()
	for n: Node2D in nodes:
		var it: Dictionary = { "node": n, "transform": n.transform, "global": n.global_transform,
			"canvas": _screen_xf(n) * n.global_transform.affine_inverse(),
			"sized": nodes.size() == 1 and _sized(n), "fits": nodes.size() == 1 and _fits(n) }
		if it.sized:
			it["size"] = n.get(&"size")
		if it.fits:
			it["fields"] = _fields_of(n)
		_items.append(it)
	match h.kind:
		"move":
			_op = Op.PENDING
		"scale":
			_op = Op.SCALE
			_hx = h.hx
			_hy = h.hy
		"rotate":
			_op = Op.ROTATE
			_pivot = _frame * _rect.get_center()
			if mb.alt_pressed and nodes.size() == 1:
				_pivot = _screen_xf(nodes[0]).origin
			_angle0 = (_press - _pivot).angle()
			_turn = 0.0
			_start_rotation = nodes[0].global_rotation if nodes.size() == 1 else 0.0
	update_overlays()


func _drag(mm: InputEventMouseMotion) -> void:
	var p: Vector2 = mm.position
	match _op:
		Op.PENDING:
			if p.distance_to(_press) > DRAG_START:
				_op = Op.MOVE
				_drag(mm)
		Op.MOVE:
			var d: Vector2 = p - _press
			if mm.shift_pressed:
				d = BoxMath.axis_lock(d)
			_apply_screen(Transform2D(0.0, d))
		Op.ROTATE:
			var turn: float = angle_difference(_angle0, (p - _pivot).angle())
			# keep turning past half a circle: unwrap against the last turn
			turn += roundf((_turn - turn) / TAU) * TAU
			turn = BoxMath.snap_turn(_start_rotation, turn, TURN_STEP if mm.shift_pressed else TURN_FINE)
			_turn = turn
			_apply_screen(BoxMath.rotate_about(_pivot, turn))
		Op.SCALE:
			if absf(_frame.determinant()) < 1e-9:
				return
			var local: Vector2 = _frame.affine_inverse() * p
			var m: Transform2D = BoxMath.scale_box(_rect, _hx, _hy, local, mm.shift_pressed, mm.alt_pressed)
			if _items.size() == 1 and _items[0].fits:
				_apply_fit(_items[0], BoxMath.xform_rect(m, _rect))
			elif _items.size() == 1 and _items[0].sized:
				_apply_size(_items[0], BoxMath.xform_rect(m, _rect))
			else:
				_apply_screen(_frame * m * _frame.affine_inverse())


## Moves every dragged node by m, a change made on screen.
func _apply_screen(m: Transform2D) -> void:
	for it: Dictionary in _items:
		var n: Node2D = it.node
		var c: Transform2D = it.canvas
		n.global_transform = c.affine_inverse() * m * c * (it.global as Transform2D)


## Resizes a node with a `size`: its box becomes r (in its local space at the press).
func _apply_size(it: Dictionary, r: Rect2) -> void:
	var n: Node2D = it.node
	var t: Transform2D = it.transform
	r.size = r.size.max(Vector2.ONE)
	n.transform = t
	n.position = t * r.position
	n.set(&"size", r.size)


## Resizes a piece that draws through internal children (Water, Waterfall, Tear): back to how it
## was at the press, then its own resize_to(r) sets its fields (it never scales).
func _apply_fit(it: Dictionary, r: Rect2) -> void:
	var n: Node2D = it.node
	n.transform = it.transform
	_set_fields(n, it.fields)
	n.call(&"resize_to", r)


## A piece resized through its fields: it has resize_to and says which fields it changes.
static func _fits(n: Node) -> bool:
	return n.has_method(&"resize_to") and n.has_method(&"resize_fields")


static func _fields_of(n: Node) -> Dictionary:
	var out: Dictionary = {}
	for f: StringName in n.call(&"resize_fields"):
		out[f] = n.get(f)
	return out


static func _set_fields(n: Node, fields: Dictionary) -> void:
	for f: StringName in fields:
		n.set(f, fields[f])


func _release(p: Vector2) -> void:
	if _op == Op.PENDING:
		_op = Op.NONE
		_items.clear()
		_pick(p)
		update_overlays()
		return
	var name: String = { Op.MOVE: "Move", Op.SCALE: "Resize", Op.ROTATE: "Rotate" }.get(_op, "Change")
	_op = Op.NONE
	var changed: bool = false
	for it: Dictionary in _items:
		var n: Node2D = it.node
		if n.transform != it.transform or (it.sized and n.get(&"size") != it.size) \
				or (it.fits and _fields_of(n) != it.fields):
			changed = true
	if changed:
		var ur: EditorUndoRedoManager = get_undo_redo()
		ur.create_action("%s %s" % [name, (_items[0].node as Node).name if _items.size() == 1 else "%d nodes" % _items.size()])
		for it: Dictionary in _items:
			var n: Node2D = it.node
			ur.add_do_property(n, &"transform", n.transform)
			ur.add_undo_property(n, &"transform", it.transform)
			if it.sized:
				ur.add_do_property(n, &"size", n.get(&"size"))
				ur.add_undo_property(n, &"size", it.size)
			if it.fits:
				var now: Dictionary = _fields_of(n)
				for f: StringName in now:
					ur.add_do_property(n, f, now[f])
					ur.add_undo_property(n, f, it.fields[f])
		ur.commit_action(false)
	_items.clear()
	update_overlays()


func _cancel() -> void:
	for it: Dictionary in _items:
		var n: Node2D = it.node
		if is_instance_valid(n):
			n.transform = it.transform
			if it.sized:
				n.set(&"size", it.size)
			if it.fits:
				_set_fields(n, it.fields)
	_op = Op.NONE
	_items.clear()
	update_overlays()


# --- clicking inside the box: pick what's under the mouse --------------------------------------

## A click outside any box: when what's picked under it (_pick_under) is a piece Godot can't pick
## (it draws through internal children and says where with edit_rect: Water, Waterfall, Tear), select that.
## Anything else is left to Godot.
func _pick_piece(mb: InputEventMouseButton) -> bool:
	if mb.shift_pressed or mb.ctrl_pressed or mb.meta_pressed or mb.alt_pressed:
		return false
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null:
		return false
	var best: Node2D = _pick_under(root, mb.position)
	if best == null or not best.has_method(&"edit_rect"):
		return false
	var sel: EditorSelection = EditorInterface.get_selection()
	sel.clear()
	sel.add_node(best)
	EditorInterface.edit_node(best)
	return true


## Selects what's under p (_pick_under: the smallest, not through water), so a click inside a big
## selected node reaches what's in it.
func _pick(p: Vector2) -> void:
	var root: Node = EditorInterface.get_edited_scene_root()
	if root == null:
		return
	var best: Node2D = _pick_under(root, p)
	if best == null:
		return
	var sel: EditorSelection = EditorInterface.get_selection()
	if sel.get_selected_nodes().size() == 1 and sel.get_selected_nodes()[0] == best:
		return
	sel.clear()
	sel.add_node(best)
	EditorInterface.edit_node(best)


## What a click at p picks: the smallest node under it, but nothing drawn behind a Water
## (BoxMath.pick). Godot's groups pick their group. Null for nothing.
func _pick_under(root: Node, p: Vector2) -> Node2D:
	var hits: Array = []
	var nodes: Array[Node2D] = []
	var order: Array[int] = [0]
	_pick_walk(root, root, p, hits, nodes, 0, 0, order)
	var i: int = BoxMath.pick(hits)
	return null if i < 0 else _group_of(nodes[i], root)


func _pick_walk(n: Node, root: Node, p: Vector2, hits: Array, nodes: Array[Node2D], layer: int,
		z: int, order: Array[int]) -> void:
	if n is CanvasItem and not (n as CanvasItem).is_visible_in_tree():
		return
	if n is CanvasLayer:
		layer = (n as CanvasLayer).layer
		z = 0
	elif n is CanvasItem:
		var ci: CanvasItem = n
		z = (z if ci.z_as_relative else 0) + ci.z_index
	order[0] += 1
	if n is Node2D and (n == root or n.owner == root):
		var b: Dictionary = _node_box(n as Node2D)
		var f: Transform2D = b.frame
		var r: Rect2 = b.rect
		if absf(f.determinant()) > 1e-9 and r.has_point(f.affine_inverse() * p):
			var area: float = absf(f.determinant()) * r.get_area()
			if n == root:
				area = INF  # the root only when nothing else is there
			hits.append({ "area": area, "key": Vector3i(layer, z, order[0]), "cover": n is Water })
			nodes.append(n as Node2D)
	for c: Node in n.get_children():
		_pick_walk(c, root, p, hits, nodes, layer, z, order)


## The outermost Godot group (the "make children unselectable" lock) above n, else n.
func _group_of(n: Node2D, root: Node) -> Node2D:
	var out: Node2D = n
	var at: Node = n.get_parent()
	while at != null and at != root.get_parent():
		if at is Node2D and at.get_meta(&"_edit_group_", false):
			out = at
		if at == root:
			break
		at = at.get_parent()
	return out

