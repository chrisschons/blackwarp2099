@tool
extends "res://addons/workshop/workspace.gd"
## The projectile shape editor (WS2): ProjectileDef.look drawn big, with its colour, hit radius
## and tail. Drag a point to move it; double-click an edge to add one; right-click a point to
## remove it (3 stay). Mirror moves a point's partner across the flight line too. Every change is
## one undo step (EditorUndoRedoManager) and marks the tab unsaved; Save writes the .tres.
## The view fits the shape, but holds still while you drag (fitting mid-drag ran away: the point
## pulled the view out, which pulled the point further). Scroll to zoom; Fit goes back.

const ACCENT: Color = Color("#ffd447")
const INK: Color = Color("#0b0a12")
const GRID: Color = Color("#ffffff10")
const HANDLE: float = 5.0
const PICK: float = 9.0

var _def: ProjectileDef
var _canvas: Control
var _info: Label
var _start: Button
var _clear: Button
var _snap: bool = true
var _mirror: bool = true
var _spin: bool = false
var _angle: float = 0.0
var _drag: int = -1
var _partner: int = -1
var _before: PackedVector2Array
var _hover: int = -1
## The scale held during a drag (0: not dragging).
var _held: float = 0.0
## Zoom over the fitted view (scroll; Fit resets).
var _zoom: float = 1.0


func _ready() -> void:
	super()
	_def = load(path) as ProjectileDef if ResourceLoader.exists(path) else null
	if _def == null:
		return
	var r: HBoxContainer = HBoxContainer.new()
	r.add_theme_constant_override(&"separation", 8)
	add_child(r)
	_start = _button(r, "Start a shape", "projectiles", _start_shape, "An arrow the size of its radius")
	_clear = _button(r, "Clear (circle)", "stop", func() -> void: _commit("Clear shape", PackedVector2Array()),
		"No look: it draws as a circle of its radius")
	for t: Array in [["Snap ½", "_snap"], ["Mirror", "_mirror"], ["Spin", "_spin"]]:
		var c: CheckBox = CheckBox.new()
		c.text = t[0]
		c.button_pressed = get(t[1])
		var field: String = t[1]
		c.toggled.connect(func(on: bool) -> void: set(field, on))
		r.add_child(c)
	_button(r, "Fit", "reload", func() -> void: _zoom = 1.0, "Fit the whole shape (scroll in the view to zoom)")
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(320, 380)
	_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_canvas.clip_contents = true
	_canvas.focus_mode = Control.FOCUS_CLICK
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_input_canvas)
	add_child(_canvas)
	_info = Label.new()
	_info.modulate = DIM
	add_child(_info)


func _process(delta: float) -> void:
	if _canvas == null or not is_visible_in_tree():
		return
	_angle = wrapf(_angle + delta * _def.spin, 0.0, TAU) if _spin and _drag < 0 else 0.0
	_start.visible = _def.look.is_empty()
	_clear.visible = not _def.look.is_empty()
	_info.text = "%d points   radius %.1f   spin %.1f rad/s   tail %d" % [_def.look.size(), _def.radius, _def.spin, _def.tail_length]
	_canvas.queue_redraw()  # (cheap; keeps up with undo and the inspector)


# ---------------- view maths ----------------

func _scale() -> float:
	if _held > 0.0:
		return _held
	return _fit() * _zoom


func _fit() -> float:
	var ext: float = maxf(_def.radius, 2.0)
	for p: Vector2 in _def.look:
		ext = maxf(ext, maxf(absf(p.x), absf(p.y)))
	return minf(_canvas.size.x, _canvas.size.y) * 0.36 / ext


func _to_screen(p: Vector2) -> Vector2:
	return _canvas.size / 2.0 + p.rotated(_angle) * _scale()


func _to_shape(s: Vector2) -> Vector2:
	var p: Vector2 = (s - _canvas.size / 2.0) / _scale()
	return p.snappedf(0.5) if _snap else p


# ---------------- drawing ----------------

func _draw_canvas() -> void:
	var c: Control = _canvas
	var mid: Vector2 = c.size / 2.0
	var k: float = _scale()
	c.draw_rect(Rect2(Vector2.ZERO, c.size), INK)
	var step: float = k * (1.0 if k > 14.0 else 5.0)  # a line per unit (or per 5 when small)
	var x: float = fmod(mid.x, step)
	while x < c.size.x:
		c.draw_line(Vector2(x, 0), Vector2(x, c.size.y), GRID)
		x += step
	var y: float = fmod(mid.y, step)
	while y < c.size.y:
		c.draw_line(Vector2(0, y), Vector2(c.size.x, y), GRID)
		y += step
	c.draw_line(Vector2(0, mid.y), Vector2(c.size.x, mid.y), Color(DIM, 0.4))  # the flight line
	c.draw_line(mid + Vector2(c.size.x * 0.4, 0), mid + Vector2(c.size.x * 0.4 - 10, -6), Color(DIM, 0.6), 1.5)
	c.draw_line(mid + Vector2(c.size.x * 0.4, 0), mid + Vector2(c.size.x * 0.4 - 10, 6), Color(DIM, 0.6), 1.5)
	if _def.tail_length > 0:  # the tail: where it was, fading and thinning behind it
		var length: float = minf(_def.tail_length * maxf(_def.speed, 60.0) / 60.0 * k, mid.x)
		var n: int = 12
		for i: int in n:
			var a: Vector2 = mid - Vector2(length * i / n, 0)
			var b: Vector2 = mid - Vector2(length * (i + 1) / n, 0)
			var f: float = 1.0 - float(i) / n
			c.draw_line(a, b, Color(_def.tail_color, f * 0.8), maxf(1.0, _def.radius * k * f))
	c.draw_arc(mid, _def.radius * k, 0.0, TAU, 48, Color(DIM, 0.5), 1.0)  # what it hits with
	if _def.look.is_empty():
		c.draw_circle(mid, _def.radius * k, _def.color)
		return
	var pts: PackedVector2Array = []
	for p: Vector2 in _def.look:
		pts.append(_to_screen(p))
	if pts.size() >= 3 and not Geometry2D.triangulate_polygon(pts).is_empty():
		c.draw_colored_polygon(pts, _def.color)
	var outline: PackedVector2Array = pts.duplicate()
	outline.append(pts[0])
	c.draw_polyline(outline, Color(ACCENT, 0.7), 1.0, true)
	if _spin and _drag < 0:
		return
	for i: int in pts.size():
		var on: bool = i == _drag or i == _hover
		c.draw_circle(pts[i], HANDLE + (2.0 if on else 0.0), ACCENT if on else Color.WHITE)
		c.draw_circle(pts[i], HANDLE - 2.0, INK)


# ---------------- editing ----------------

func _handle_at(s: Vector2) -> int:
	for i: int in _def.look.size():
		if _to_screen(_def.look[i]).distance_to(s) <= PICK:
			return i
	return -1


func _input_canvas(e: InputEvent) -> void:
	var mm: InputEventMouseMotion = e as InputEventMouseMotion
	if mm != null:
		if _drag >= 0:
			var look: PackedVector2Array = _def.look.duplicate()
			var p: Vector2 = _to_shape(mm.position)
			look[_drag] = p
			if _partner >= 0:
				look[_partner] = Vector2(p.x, -p.y)
			_def.look = look
		else:
			_hover = _handle_at(mm.position)
		return
	var mb: InputEventMouseButton = e as InputEventMouseButton
	if mb == null:
		return
	if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
		if _drag < 0:
			_zoom = clampf(_zoom * (1.15 if mb.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.15), 0.1, 10.0)
		_canvas.accept_event()
		return
	if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click:
		_insert_at(mb.position)
	elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
		_drag = _handle_at(mb.position)
		_held = _scale() if _drag >= 0 else 0.0
		_before = _def.look.duplicate()
		_partner = _partner_of(_drag) if _mirror else -1
	elif mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed and _drag >= 0:
		var after: PackedVector2Array = _def.look.duplicate()
		_drag = -1
		# (the view refits around the new shape; keep the same size on screen)
		var fit: float = _fit()
		_zoom = clampf(_held / maxf(fit, 0.0001), 0.1, 10.0)
		_held = 0.0
		if after != _before:
			_def.look = _before
			_commit("Move point", after)
	elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
		var i: int = _handle_at(mb.position)
		if i >= 0 and _def.look.size() > 3:
			var look: PackedVector2Array = _def.look.duplicate()
			look.remove_at(i)
			_commit("Remove point", look)
	_canvas.accept_event()


## The point mirrored across the flight line from point i (-1 if none, or i is on the line).
func _partner_of(i: int) -> int:
	if i < 0 or absf(_def.look[i].y) < 0.01:
		return -1
	var want: Vector2 = Vector2(_def.look[i].x, -_def.look[i].y)
	for j: int in _def.look.size():
		if j != i and _def.look[j].distance_to(want) < 0.6:
			return j
	return -1


func _insert_at(s: Vector2) -> void:
	var n: int = _def.look.size()
	if n < 2:
		return
	var best: int = -1
	var bd: float = PICK
	for i: int in n:
		var a: Vector2 = _to_screen(_def.look[i])
		var b: Vector2 = _to_screen(_def.look[(i + 1) % n])
		var d: float = Geometry2D.get_closest_point_to_segment(s, a, b).distance_to(s)
		if d < bd:
			bd = d
			best = i
	if best < 0:
		return
	var look: PackedVector2Array = _def.look.duplicate()
	look.insert(best + 1, _to_shape(s))
	_commit("Add point", look)


func _start_shape() -> void:
	var r: float = maxf(_def.radius, 2.0)
	_commit("Start shape", PackedVector2Array([Vector2(r * 2.0, 0), Vector2(-r, r), Vector2(-r * 0.4, 0), Vector2(-r, -r)]))


## One undo step that sets the look; marks the tab unsaved.
func _commit(action: String, look: PackedVector2Array) -> void:
	var ur: EditorUndoRedoManager = EditorInterface.get_editor_undo_redo()
	ur.create_action(action, UndoRedo.MERGE_DISABLE, _def)
	ur.add_do_property(_def, &"look", look)
	ur.add_undo_property(_def, &"look", _def.look.duplicate())
	ur.commit_action()
	if view != null:
		view.call(&"mark_edited")
