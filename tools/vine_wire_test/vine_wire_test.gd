extends Node2D

const CANVAS := Vector2(1280, 720)
const PANEL_SIZE := Vector2(550, 440)
const VINE_PANEL := Vector2(74, 204)
const WIRE_PANEL := Vector2(656, 204)
const ANCHOR := Vector2(90, 215)
const START := Vector2(362, 176)
const TRAVEL_MIN := Vector2(185, 65)
const TRAVEL_MAX := Vector2(440, 306)
const LINKS := 24
const VINE_LENGTH := 380.0
const WIRE_LENGTH := 405.0
const INK := Color("#0f181c")
const MINT := Color("#addd9b")
const COPPER := Color("#f6b878")
const TEXT := Color("#e0ece5")
const MUTED := Color("#95a9a5")

var _target: Vector2 = START
var _vine_goal: Vector2 = START
var _vine := PackedVector2Array()
var _wire := PackedVector2Array()
var _wire_previous := PackedVector2Array()
var _dragging: bool = false
var _drag_offset := Vector2.ZERO
var _time: float = 0.0
@onready var _font: Font = ThemeDB.fallback_font


func _ready() -> void:
	get_viewport().size_changed.connect(_fit_canvas)
	_fit_canvas()
	_reset()


func _fit_canvas() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	var fit: float = minf(viewport_size.x / CANVAS.x, viewport_size.y / CANVAS.y)
	scale = Vector2.ONE * fit
	position = (viewport_size - CANVAS * fit) * 0.5


func _reset() -> void:
	_target = START
	_vine_goal = START
	_dragging = false
	_time = 0.0
	_vine.resize(LINKS + 1)
	_wire.resize(LINKS + 1)
	for index in range(LINKS + 1):
		var along: float = float(index) / LINKS
		var point: Vector2 = ANCHOR.lerp(START, along)
		var envelope: float = sin(along * PI)
		_vine[index] = point - Vector2(0, 100.0 * envelope)
		_wire[index] = point + Vector2(0, 130.0 * envelope)
	_wire_previous = _wire.duplicate()
	for step in range(60):
		_step_wire(1.0 / 60.0)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_reset()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mouse: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_dragging = event.pressed and mouse.distance_to(VINE_PANEL + _target) <= 28.0
		if _dragging:
			_drag_offset = VINE_PANEL + _target - mouse
	elif event is InputEventMouseMotion and _dragging:
		var mouse: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
		_target = (mouse - VINE_PANEL + _drag_offset).clamp(TRAVEL_MIN, TRAVEL_MAX)


func _physics_process(delta: float) -> void:
	_time += delta
	_vine_goal = _vine_goal.lerp(_target, 1.0 - exp(-9.0 * delta))
	_step_vine()
	_step_wire(delta)
	queue_redraw()


func _step_vine() -> void:
	var link: float = VINE_LENGTH / LINKS
	# Start with the intended arch and traveling wave, then fit the chain to the goal.
	var axis: Vector2 = ANCHOR.direction_to(_vine_goal)
	var normal: Vector2 = Vector2(axis.y, -axis.x)
	for index in range(LINKS + 1):
		var along: float = float(index) / LINKS
		var wave: float = sin(along * TAU * 1.7 - _time * 4.0) * 24.0
		_vine[index] = ANCHOR.lerp(_vine_goal, along) + normal * sin(along * PI) * (88.0 + wave)
	for iteration in range(10):
		_vine[LINKS] = _vine_goal
		for index in range(LINKS - 1, -1, -1):
			_vine[index] = _vine[index + 1] + _vine[index + 1].direction_to(_vine[index]) * link
		_vine[0] = ANCHOR
		for index in range(1, LINKS + 1):
			_vine[index] = _vine[index - 1] + _vine[index - 1].direction_to(_vine[index]) * link


func _step_wire(delta: float) -> void:
	var gravity := Vector2(0, 1050.0 * delta * delta)
	for index in range(1, LINKS):
		var current: Vector2 = _wire[index]
		_wire[index] += (current - _wire_previous[index]) * 0.97 + gravity
		_wire_previous[index] = current
	_wire[0] = ANCHOR
	_wire[LINKS] = _target
	var link: float = WIRE_LENGTH / LINKS
	for iteration in range(18):
		for index in range(LINKS):
			var span: Vector2 = _wire[index + 1] - _wire[index]
			var distance: float = span.length()
			if distance < 0.001:
				continue
			var correction: Vector2 = span * (1.0 - link / distance)
			if index == 0:
				_wire[index + 1] -= correction
			elif index == LINKS - 1:
				_wire[index] += correction
			else:
				_wire[index] += correction * 0.5
				_wire[index + 1] -= correction * 0.5


func _draw() -> void:
	draw_rect(Rect2(-position / scale, get_viewport_rect().size / scale), Color("#10171a"))
	draw_string(_font, Vector2(74, 86), "Vine and wire", HORIZONTAL_ALIGNMENT_LEFT, -1, 46, TEXT)
	draw_string(_font, Vector2(76, 129), "Drag the green handle. Both panels receive the same motion.", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, MUTED)
	draw_string(_font, Vector2(1127, 129), "R  Reset", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, MUTED)
	_draw_panel(VINE_PANEL, "Vine", MINT)
	_draw_panel(WIRE_PANEL, "Wire", COPPER)
	draw_set_transform(VINE_PANEL)
	_draw_vine()
	_draw_anchor(MINT)
	_draw_target(MINT, true)
	draw_set_transform(WIRE_PANEL)
	draw_polyline(_wire, INK, 10.0, true)
	draw_polyline(_wire, COPPER.darkened(0.32), 6.0, true)
	draw_polyline(_wire, COPPER, 2.0, true)
	_draw_anchor(COPPER)
	_draw_target(COPPER, false)
	draw_set_transform(Vector2.ZERO)


func _draw_panel(origin: Vector2, title: String, accent: Color) -> void:
	draw_rect(Rect2(origin, PANEL_SIZE), Color("#192528"))
	draw_rect(Rect2(origin, PANEL_SIZE), Color("#34484a"), false, 1.0)
	draw_string(_font, origin + Vector2(25, 41), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, accent)
	var drag_area := Rect2(origin + TRAVEL_MIN, TRAVEL_MAX - TRAVEL_MIN)
	draw_rect(drag_area, Color("#213033"), false, 1.0)
	for x in range(204, 440, 24):
		for y in range(84, 306, 24):
			draw_circle(origin + Vector2(x, y), 1.0, Color("#34474a"))


func _draw_vine() -> void:
	for outline: bool in [true, false]:
		for index in range(LINKS):
			var along: float = float(index) / LINKS
			var width: float = lerpf(24.0, 3.0, along)
			var tint: Color = MINT.darkened(lerpf(0.54, 0.16, along))
			if outline:
				width += 5.0
				tint = INK
			draw_line(_vine[index], _vine[index + 1], tint, width, true)
			draw_circle(_vine[index], width * 0.5, tint, true, -1.0, true)
	for index in range(4, LINKS - 2, 4):
		var direction: Vector2 = _vine[index - 1].direction_to(_vine[index + 1])
		var side: float = 1.0 if index % 8 == 0 else -1.0
		var point: Vector2 = _vine[index]
		var leaf: Vector2 = point - direction * 14.0 + direction.orthogonal() * side * 18.0
		draw_colored_polygon(PackedVector2Array([point, leaf + direction * 9.0, leaf, leaf - direction * 8.0]), MINT.darkened(0.31))


func _draw_anchor(accent: Color) -> void:
	draw_circle(ANCHOR, 17.0, INK, true, -1.0, true)
	draw_arc(ANCHOR, 12.0, 0.0, TAU, 32, accent.darkened(0.4), 2.0, true)
	draw_circle(ANCHOR, 4.0, accent, true, -1.0, true)


func _draw_target(accent: Color, draggable: bool) -> void:
	var radius: float = 15.0 if draggable else 10.0
	draw_circle(_target, radius, INK, true, -1.0, true)
	draw_arc(_target, radius, 0.0, TAU, 32, accent, 2.0, true)
	draw_circle(_target, 4.0, accent, true, -1.0, true)
