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
var _rings: Array[Dictionary] = []  ## { at, radius, color, t }

const RING_LIFE: float = 0.28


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


## The ring that opens out from a blast: 0.4 → 1 of its radius, thinning and fading.
func ring(at: Vector2, radius: float, color: Color) -> void:
	_rings.append({ "at": at, "radius": radius, "color": color, "t": 0.0 })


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
	for r: Dictionary in _rings:
		r.t += delta
	_rings = _rings.filter(func(r: Dictionary) -> bool: return r.t < RING_LIFE)
	queue_redraw()


func _remove(i: int) -> void:
	var last: int = _pos.size() - 1
	_pos[i] = _pos[last]; _vel[i] = _vel[last]; _life[i] = _life[last]
	_max[i] = _max[last]; _size[i] = _size[last]; _color[i] = _color[last]
	_pos.resize(last); _vel.resize(last); _life.resize(last)
	_max.resize(last); _size.resize(last); _color.resize(last)


func _draw() -> void:
	for r: Dictionary in _rings:
		var k: float = r.t / RING_LIFE
		var c: Color = r.color
		c.a *= 1.0 - k
		draw_arc(r.at, r.radius * lerpf(0.4, 1.0, k), 0.0, TAU, 48, c, 12.0 * lerpf(1.0, 1.0 / 3.0, k))
	for i: int in _pos.size():
		var k: float = 1.0 - _life[i] / _max[i]  # 0 → 1 over its life
		var c: Color = _color[i]
		c.a *= 1.0 if k < 1.0 / 3.0 else 1.0 - (k - 1.0 / 3.0) * 1.5  # holds, then fades
		draw_circle(_pos[i], _size[i], c)
