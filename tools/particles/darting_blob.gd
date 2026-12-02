extends Node2D

const HOLD: float = 1.15
const DART: float = 0.17
const POINTS: Array[Vector2] = [
	Vector2(260, 325), Vector2(775, 215), Vector2(540, 369), Vector2(375, 175),
]

var ink_color: Color
var _elapsed: float = 0.0
var _clock: float = 0.0
var _next_point: int = 1
var _from: Vector2
var _to: Vector2
var _direction: Vector2 = Vector2.RIGHT
var _darting: bool = false


func start(color: Color) -> void:
	ink_color = color
	position = POINTS[0]
	queue_redraw()


func dart_to(point: Vector2) -> void:
	if position.distance_squared_to(point) < 16.0:
		return
	_from = position
	_to = point
	_direction = _from.direction_to(_to)
	_elapsed = 0.0
	_darting = true


func _physics_process(delta: float) -> void:
	_elapsed += delta
	_clock += delta
	if _darting:
		var progress: float = minf(_elapsed / DART, 1.0)
		position = _from.lerp(_to, smoothstep(0.0, 1.0, progress))
		if progress >= 1.0:
			_darting = false
			_elapsed = 0.0
	elif _elapsed >= HOLD:
		if position.distance_squared_to(POINTS[_next_point]) < 16.0:
			_advance_point()
		dart_to(POINTS[_next_point])
		_advance_point()
	queue_redraw()


func _advance_point() -> void:
	_next_point = (_next_point + 1) % POINTS.size()


func _draw() -> void:
	var pulse: float = sin(_clock * 4.8)
	var stretch: float = sin(PI * clampf(_elapsed / DART, 0.0, 1.0)) if _darting else 0.0
	var squash: float = 0.19 * (1.0 - smoothstep(0.0, 0.16, _elapsed)) if not _darting else 0.0
	var proportions: Vector2 = Vector2(1.0 + stretch * 1.55 - squash, 1.0 - stretch * 0.52 + squash)
	draw_set_transform(Vector2.ZERO, _direction.angle(), proportions)
	draw_circle(Vector2.ZERO, 25.0 + pulse * 1.6, ink_color, true, -1.0, true)
	draw_circle(Vector2(-13, -7 + pulse * 3.0), 13.5, ink_color, true, -1.0, true)
	draw_circle(Vector2(10, 12 - pulse * 2.0), 14.5, ink_color, true, -1.0, true)
	draw_set_transform(Vector2.ZERO)
