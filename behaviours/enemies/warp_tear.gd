class_name WarpTear
extends Node2D
## A long thin tear in the air, left behind by something flying (the Warp Wyrmling): it opens a moment after it's
## drawn, hurts whoever touches it, and closes again from its start to its end. add() a point at a time; done()
## when there's no more to come.

## Seconds from a point being drawn till it's open; how long it stays open; how long it takes to close.
var opens: float = 0.5
var lasts: float = 1.9
var closes: float = 0.4
var width: float = 13.0

const EDGE: Color = Color("#e6d4ff")
const GLOW: Color = Color("#8a4dff")
const EVERY_PX: float = 16.0

var _pts: PackedVector2Array = []
var _born: PackedFloat32Array = []
var _t: float = 0.0
var _done: bool = false


func _init() -> void:
	z_index = -1


## The tear goes on to here (a world point).
func add(at: Vector2) -> void:
	if _pts.is_empty() or _pts[-1].distance_to(at) >= EVERY_PX:
		_pts.append(at)
		_born.append(_t)


func done() -> void:
	_done = true


## How open a bit of it is, `age` s after it was drawn: 0 to 1.
func open_at(age: float) -> float:
	return smoothstep(opens * 0.7, opens, age) * (1.0 - smoothstep(opens + lasts, opens + lasts + closes, age))


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	_t += delta
	while not _pts.is_empty() and _t - _born[0] > opens + lasts + closes:
		_pts.remove_at(0)
		_born.remove_at(0)
	if _pts.is_empty():
		if _done:
			queue_free()
		return
	queue_redraw()
	for i: int in _pts.size() - 1:
		var k: float = open_at(_t - _born[i])
		if k > 0.6 and _pts[i].distance_to(_pts[i + 1]) < 200.0 and FoeKit.hurt_line(combat, _pts[i], _pts[i + 1], width * k * 0.6):
			return


func _draw() -> void:
	var n: int = _pts.size()
	for layer: Array in [[EDGE, 7.0, 1.0], [GLOW, 3.5, 1.0], [Color.BLACK, 0.0, 0.8]]:
		for i: int in n - 1:
			if _pts[i].distance_to(_pts[i + 1]) > 200.0:
				continue
			var age: float = _t - _born[i]
			var k: float = open_at(age)
			var ends: float = minf(1.0, 0.25 + 0.25 * minf(i, n - 2 - i))
			var w: float = width * k * ends * (1.0 + 0.3 * sin(i * 2.3 + _t * 9.0)) * 2.0 * layer[2] + layer[1]
			if k <= 0.02:  # not open yet: a thin line, flickering quicker as it gets near
				if layer[0] == Color.BLACK or age > opens:
					continue
				w = layer[1] * (0.45 + 0.4 * absf(sin(age * 26.0)))
			draw_line(_pts[i], _pts[i + 1], layer[0], w)
			draw_circle(_pts[i + 1], w * 0.5, layer[0])
