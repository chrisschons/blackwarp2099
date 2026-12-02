extends Node2D

const TRAILS: Array[EffectDef] = [
	preload("res://tools/particles/needle_trail.tres"),
	preload("res://tools/particles/ink_bolt_trail.tres"),
	preload("res://tools/particles/shell_trail.tres"),
]
const SPEEDS: Array[float] = [1500.0, 770.0, 530.0]
const HEAD_SIZES: Array[Vector2] = [Vector2(24, 3), Vector2(20, 8), Vector2(25, 11)]
const SOURCE: Vector2 = Vector2(160, 314)
const RELOAD: float = 1.65

var _fx: Fx
var _impact: EffectDef
var _slot: int
var _target: Vector2
var _aim: Vector2
var _shot: Node2D
var _trail: Dictionary = {}
var _wait: float = 0.0


func start(fx: Fx, slot: int, impact: EffectDef, target: Vector2) -> void:
	_fx = fx
	_slot = slot
	_impact = impact
	_shot = Node2D.new()
	add_child(_shot)
	fire_at(target)


func fire_at(target: Vector2) -> void:
	_stop_trail()
	_target = target
	_aim = SOURCE.direction_to(_target)
	_shot.position = SOURCE
	_shot.reset_physics_interpolation()
	_trail = _fx.play(TRAILS[_slot], {"host": _shot, "dir": _aim})
	_wait = 0.0
	queue_redraw()


func _stop_trail() -> void:
	if not _trail.is_empty():
		_trail.stopped = true
		_trail = {}


func _physics_process(delta: float) -> void:
	if _trail.is_empty():
		_wait -= delta
		if _wait <= 0.0:
			fire_at(_target)
		return
	_shot.position = _shot.position.move_toward(_target, SPEEDS[_slot] * delta)
	if _shot.position.is_equal_approx(_target):
		_stop_trail()
		_fx.play(_impact, {"at": _target, "dir": _aim})
		_wait = RELOAD
	queue_redraw()


func _draw() -> void:
	var panel: Color = Color("#47515e")
	var marker: Color = Color("#7d8994")
	draw_circle(SOURCE, 20.0, panel, false, 2.0, true)
	draw_line(SOURCE, SOURCE + _aim * 29.0, marker, 3.0, true)
	draw_arc(_target, 21.0, 0.0, TAU, 24, marker, 1.0, true)
	draw_line(_target - Vector2(30, 0), _target - Vector2(23, 0), marker, 1.0, true)
	draw_line(_target + Vector2(23, 0), _target + Vector2(30, 0), marker, 1.0, true)
	if _trail.is_empty():
		return
	var dims: Vector2 = HEAD_SIZES[_slot]
	draw_set_transform(_shot.position, _aim.angle())
	var head: PackedVector2Array = [
		Vector2(dims.x, 0), Vector2(0, -dims.y), Vector2(-dims.x, 0), Vector2(0, dims.y),
	]
	draw_colored_polygon(head, _impact.color)
	head.append(head[0])
	draw_polyline(head, Color("#0c0b14"), 1.4, true)
	draw_set_transform(Vector2.ZERO)
