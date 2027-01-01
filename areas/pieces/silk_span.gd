@tool
class_name SilkSpan
extends Node2D
## A sheet of spider silk stretched between two points (two trunks): it hangs in rows with threads across
## them and dew on it. Fly through and it bends with you, slows you a little, and springs back. Put it at one
## end; `to` is the other.

@export var to: Vector2 = Vector2(700, 60):
	set(v):
		to = v
		_make()
## How tall the sheet is, and how far its middle hangs down.
@export_range(40, 1600, 10, "suffix:px") var tall: float = 320.0:
	set(v):
		tall = v
		_make()
@export_range(0, 600, 10, "suffix:px") var sag: float = 90.0:
	set(v):
		sag = v
		_make()
@export_range(2, 14) var rows: int = 6:
	set(v):
		rows = v
		_make()
@export var seed: int = 1:
	set(v):
		seed = v
		_make()
## Your speed in it, as a share of the usual (1: it doesn't slow you).
@export_range(0.1, 1, 0.05) var slow: float = 0.65
@export_group("Look")
@export var color: Color = Color("#f6ecff")
@export var dew: Color = Color("#7af0ff")

const STEP: float = 46.0

var _rest: Array[PackedVector2Array] = []
var _dew: Array[Vector3] = []  ## row, column, radius
var _push: Vector2 = Vector2.ZERO  ## how far it's bent, and how fast that changes
var _vel: Vector2 = Vector2.ZERO
var _at: Vector2 = Vector2.ZERO  ## where


func _ready() -> void:
	_make()
	set_physics_process(not Engine.is_editor_hint())


func _make() -> void:
	if not is_node_ready():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	_rest.clear()
	_dew.clear()
	var n: int = maxi(4, int(to.length() / STEP))
	for r: int in rows:
		var v: float = float(r) / (rows - 1)
		var line: PackedVector2Array = []
		var own: float = rng.randf_range(-0.25, 0.25) * tall / rows
		for i: int in n + 1:
			line.append(point(to, tall, sag, float(i) / n, v) + Vector2(0, own))
		_rest.append(line)
		for i: int in range(1, n):
			if rng.randf() < 0.22:
				_dew.append(Vector3(r, i, rng.randf_range(3.5, 8.0)))
	queue_redraw()


## A point on the sheet: `u` along it, `v` down it. The ends gather in, so it's narrower there.
static func point(end: Vector2, high: float, hang: float, u: float, v: float) -> Vector2:
	var belly: float = sin(PI * u)
	return end * u + Vector2(0, hang * belly + high * (v - 0.5) * (1.0 - 0.45 * belly))


## Where a point is while it's bent by `push` round `at`.
static func bent(p: Vector2, at: Vector2, push: Vector2) -> Vector2:
	return p + push * exp(-p.distance_squared_to(at) / 48000.0)


## Whether `p` is in the sheet.
static func inside(end: Vector2, high: float, hang: float, p: Vector2) -> bool:
	var u: float = p.x / end.x if absf(end.x) > 1.0 else -1.0
	if u < 0.02 or u > 0.98:
		return false
	return p.y > point(end, high, hang, u, 0.0).y and p.y < point(end, high, hang, u, 1.0).y


func _physics_process(delta: float) -> void:
	if Combat.current == null or Combat.current.player == null or Combat.frozen():
		return
	var p: Player = Combat.current.player
	var you: Vector2 = to_local(p.global_position)
	if inside(to, tall, sag, you):
		_at = you if _push.length() < 4.0 else _at.lerp(you, minf(1.0, delta * 8.0))
		_vel += p.velocity * delta * 9.0
		p.mire(slow)
	elif _push.length_squared() < 0.2 and _vel.length_squared() < 4.0:
		return
	_vel += (-_push * 130.0 - _vel * 5.0) * delta
	_push = (_push + _vel * delta).limit_length(130.0)
	queue_redraw()


func _draw() -> void:
	if _rest.is_empty():
		return
	var now: Array[PackedVector2Array] = []
	for l: PackedVector2Array in _rest:
		var o: PackedVector2Array = l.duplicate()
		for i: int in range(1, o.size() - 1):
			o[i] = bent(o[i], _at, _push)
		now.append(o)
	var cross: PackedVector2Array = []
	for i: int in range(1, now[0].size() - 1):
		for r: int in now.size() - 1:
			if (i * 7 + r * 3 + seed) % 5 != 0:  # (a few are missing)
				cross.append(now[r][i])
				cross.append(now[r + 1][i].lerp(now[r + 1][i - 1], 0.3))
	for o: PackedVector2Array in now:
		draw_polyline(o, InkPen.INK, 7.0)
	draw_multiline(cross, InkPen.INK, 5.5)
	draw_multiline(cross, color.darkened(0.12), 2.5)
	for o: PackedVector2Array in now:
		draw_polyline(o, color, 3.5)
	for d: Vector3 in _dew:
		var c: Vector2 = now[int(d.x)][int(d.y)]
		draw_circle(c, d.z + 2.0, InkPen.INK)
		draw_circle(c, d.z, dew)
