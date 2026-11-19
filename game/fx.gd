class_name Fx
extends Node2D
## Ink spray and sparks: one node, plain arrays, drawn in _draw (from content/effects/ink.json and
## sparks.json). Keeps running during hitstop.

const INK: Color = Color("#0b0a12")

var _pos: PackedVector2Array = []
var _vel: PackedVector2Array = []
var _life: PackedFloat32Array = []
var _max: PackedFloat32Array = []
var _size: PackedFloat32Array = []
var _color: PackedColorArray = []


## A spray of droplets thrown along `dir` (arc 2.2 rad). power scales speed and the droplets' size.
func ink(at: Vector2, dir: Vector2, color: Color, count: int, power: float = 1.0) -> void:
	var a0: float = dir.angle() if dir != Vector2.ZERO else randf() * TAU
	for i: int in count:
		var a: float = a0 + (randf() - 0.5) * 2.2
		var speed: float = (80.0 + randf() * 260.0) * power
		_add(at, Vector2.from_angle(a) * speed, 0.35 + randf() * 0.5, 1.5 + randf() * 3.5 * power, color)


## A quick puff in every direction (muzzle flashes, small hits).
func sparks(at: Vector2, color: Color, count: int, power: float) -> void:
	for i: int in count:
		var speed: float = 60.0 + randf() * 160.0 * power
		_add(at, Vector2.from_angle(randf() * TAU) * speed, 0.12 + randf() * 0.15, 1.0 + randf() * 1.5, color)


func _add(p: Vector2, v: Vector2, life: float, size: float, color: Color) -> void:
	_pos.append(p)
	_vel.append(v)
	_life.append(life)
	_max.append(life)
	_size.append(size)
	_color.append(color)


func _physics_process(delta: float) -> void:
	var drag: float = exp(-6.0 * delta)
	var i: int = 0
	while i < _pos.size():
		_life[i] -= delta
		if _life[i] <= 0.0:
			_remove(i)
			continue
		_vel[i] *= drag
		_pos[i] += _vel[i] * delta
		i += 1
	queue_redraw()


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]; _vel[i] = _vel[last]; _life[i] = _life[last]
	_max[i] = _max[last]; _size[i] = _size[last]; _color[i] = _color[last]
	_pos.resize(last); _vel.resize(last); _life.resize(last)
	_max.resize(last); _size.resize(last); _color.resize(last)


func _draw() -> void:
	for i: int in _pos.size():
		var k: float = 1.0 - _life[i] / _max[i]  # 0 → 1 over its life
		var c: Color = _color[i]
		c.a *= 1.0 if k < 1.0 / 3.0 else 1.0 - (k - 1.0 / 3.0) * 1.5  # holds, then fades
		draw_circle(_pos[i], _size[i], c)
