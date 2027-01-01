@tool
class_name StormBolt
extends Node2D
## Lightning that keeps striking the same spot (a mast, a spire): from the node to `to`, every few seconds,
## another crooked way each time. Only to look at: it doesn't hurt.

@export var to: Vector2 = Vector2(0, 700):
	set(v):
		to = v
		_strike(1)
## Seconds between strikes, about.
@export_range(0.5, 30, 0.1, "suffix:s") var every: float = 4.0
@export_range(4, 60, 1, "suffix:px") var width: float = 18.0
@export var color: Color = Color("#fff6a8")
@export var glow: Color = Color("#7ad8ff")
## Played where it lands.
@export var spark: EffectDef

## How long it shows.
const LAST: float = 0.32

var _lines: Array[PackedVector2Array] = []  ## the bolt, then its branches
var _wait: float = 1.0
var _left: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = hash(position)
	_wait = _rng.randf() * every
	if Engine.is_editor_hint():
		_strike(1)


func _strike(seed: int) -> void:
	_rng.seed = seed if Engine.is_editor_hint() else _rng.seed
	_lines = [path(to, 0.13, _rng)]
	for i: int in 3:
		var from: int = _rng.randi_range(3, _lines[0].size() - 5)
		var off: Vector2 = to.rotated(_rng.randf_range(0.4, 0.9) * (1.0 if i % 2 else -1.0)) * _rng.randf_range(0.12, 0.3)
		var b: PackedVector2Array = path(off, 0.16, _rng, 3)
		for j: int in b.size():
			b[j] += _lines[0][from]
		_lines.append(b)
	_left = LAST
	queue_redraw()


## A crooked line from (0, 0) to `end`: split in half `times` times, each middle pushed aside by up to `rough`
## of the half's length.
static func path(end: Vector2, rough: float, rng: RandomNumberGenerator, times: int = 5) -> PackedVector2Array:
	var out: PackedVector2Array = [Vector2.ZERO, end]
	for t: int in times:
		var next: PackedVector2Array = [out[0]]
		for i: int in out.size() - 1:
			var d: Vector2 = out[i + 1] - out[i]
			next.append(out[i] + d * 0.5 + d.orthogonal() * rng.randf_range(-rough, rough) * 1.6)
			next.append(out[i + 1])
		out = next
	return out


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.frozen():
		return
	if _left > 0.0:
		_left -= delta
		queue_redraw()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = every * _rng.randf_range(0.5, 1.5)
	var a: Area = Area.current(self)
	if a != null and not (global_transform * Rect2(Vector2.ZERO, to).abs().grow(300.0)).intersects(a.view_rect()):
		return
	_strike(0)
	if spark != null and Combat.current != null:
		Combat.current.fx.play(spark, { "at": to_global(to), "dir": Vector2.UP, "power": 1.4, "color": glow })


func _draw() -> void:
	if _lines.is_empty() or (_left <= 0.0 and not Engine.is_editor_hint()):
		return
	var k: float = 1.0 if Engine.is_editor_hint() else clampf(_left / LAST, 0.0, 1.0)
	if k < 0.75 and k > 0.6:
		return  # (it flickers once)
	for i: int in _lines.size():
		var w: float = width * (1.0 if i == 0 else 0.5) * (0.35 + 0.65 * k)
		draw_polyline(_lines[i], InkPen.INK, w + 9.0)
		draw_polyline(_lines[i], glow, w + 1.0)
		draw_polyline(_lines[i], color, w * 0.5)
