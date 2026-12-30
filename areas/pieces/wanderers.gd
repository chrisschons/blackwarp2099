@tool
class_name Wanderers
extends Node2D
## Strange shapes milling about in the distance: silhouettes that wander left and right along `width` from
## the node's position, on a ground line at its height. Scenery only. They stop and stare when you come
## close. Put them in a back layer with a FogBank in front.

enum Kind { STILT, HUMP, NECK, LANTERN }
## They notice you from this far off (px sideways).
const NOTICE: float = 260.0

@export_range(50, 8000, 10, "suffix:px") var width: float = 1280.0
@export var kinds: Array[Kind] = [Kind.STILT, Kind.HUMP, Kind.NECK, Kind.LANTERN]
@export_range(1, 12) var count: int = 4:
	set(v):
		count = v
		_make()
@export var seed: int = 1:
	set(v):
		seed = v
		_make()
## The height of a middling one.
@export_range(20, 1500, 10, "suffix:px") var height: float = 260.0:
	set(v):
		height = v
		_make()
@export_range(0, 200, 1, "suffix:px/s") var speed: float = 16.0
@export var color: Color = Color("#4d6157")
@export var eyes: Color = Color("#ffe08a")

var walkers: Array[Dictionary] = []  ## { kind, x, way, size, pace, t, look, blink }
var _base: Transform2D  ## the one being drawn


func _ready() -> void:
	_make()


func _make() -> void:
	if not is_node_ready():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	walkers.clear()
	for i: int in count if not kinds.is_empty() else 0:
		walkers.append({ "kind": kinds[i % kinds.size()], "x": width * (i + rng.randf_range(0.2, 0.8)) / count,
			"way": 1.0 if rng.randf() < 0.5 else -1.0, "size": height * rng.randf_range(0.7, 1.25),
			"pace": rng.randf_range(0.7, 1.3), "t": rng.randf() * 60.0, "look": 0.0, "blink": rng.randf() * 5.0 })
	queue_redraw()


## A walker's next step: turns round at the ends.
static func wander(x: float, way: float, dist: float, span: float) -> Vector2:
	x += way * dist
	if x < 0.0:
		return Vector2(-x, 1.0)
	if x > span:
		return Vector2(2.0 * span - x, -1.0)
	return Vector2(x, way)


func _process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.current == null or Combat.current.player == null:
		return
	var a: Area = Area.current(self)
	if a != null and not (global_transform * Rect2(-height, -height * 2.0, width + height * 2.0, height * 2.2)).intersects(a.view_rect()):
		return
	var you: float = to_local(Combat.current.player.global_position).x
	for w: Dictionary in walkers:
		var near: bool = absf(you - w.x) < NOTICE
		w.look = move_toward(w.look, 1.0 if near else 0.0, delta * 1.5)
		var go: float = delta * w.pace * (1.0 - float(w.look))
		w.t += go + delta * 0.15
		var next: Vector2 = wander(w.x, w.way, go * speed, width)
		w.x = next.x
		w.way = next.y
		w.blink = fposmod(w.blink + delta, 5.0)
	queue_redraw()


func _draw() -> void:
	var you: Vector2 = to_local(Combat.current.player.global_position) if not Engine.is_editor_hint() and Combat.current != null and Combat.current.player != null else Vector2.ZERO
	for w: Dictionary in walkers:
		_base = Transform2D(0.0, Vector2(w.way, 1.0), 0.0, Vector2(w.x, 0))
		draw_set_transform_matrix(_base)
		var toward: Vector2 = ((you - Vector2(w.x, -float(w.size))) * Vector2(w.way, 1.0)).normalized() * float(w.look)
		match w.kind:
			Kind.STILT:
				_stilt(w.size, w.t, toward, w.blink)
			Kind.HUMP:
				_hump(w.size, w.t)
			Kind.NECK:
				_neck(w.size, w.t, toward, w.blink)
			Kind.LANTERN:
				_lantern(w.size, w.t)
	draw_set_transform(Vector2.ZERO)


func _eye(p: Vector2, r: float, toward: Vector2, blink: float) -> void:
	if blink < 0.14:
		return
	draw_circle(p, r, eyes)
	draw_circle(p + toward * r * 0.45, r * 0.45, color.darkened(0.6))


## A round body high up on six long legs.
func _stilt(h: float, t: float, toward: Vector2, blink: float) -> void:
	var c: Vector2 = Vector2(0, -h * 0.86 + sin(t * 2.2) * h * 0.015)
	for i: int in 6:
		var s: float = (i - 2.5) / 2.5
		var ph: float = fposmod(t * 0.55 + i * 0.37, 1.0)
		var plant: float = lerpf(0.5, -0.5, ph / 0.7) if ph < 0.7 else lerpf(-0.5, 0.5, (ph - 0.7) / 0.3)
		var foot: Vector2 = Vector2(s * h * 0.34 + plant * h * 0.16, 0.0 if ph < 0.7 else -sin((ph - 0.7) / 0.3 * PI) * h * 0.09)
		var knee: Vector2 = Vector2(lerpf(c.x, foot.x, 0.65) + s * h * 0.1, -h * (0.98 - absf(s) * 0.12))
		draw_polyline([c, knee, foot], color, h * 0.022)
		draw_circle(knee, h * 0.018, color)
	draw_set_transform_matrix(get_draw_at(c, Vector2(1.35, 0.8)))
	draw_circle(Vector2.ZERO, h * 0.13, color)
	draw_set_transform_matrix(get_draw_at(Vector2.ZERO, Vector2.ONE))
	for i: int in 5:
		var x: float = (i - 2) * h * 0.06
		draw_polyline([c + Vector2(x, h * 0.08), c + Vector2(x + sin(t * 1.4 + i) * h * 0.02, h * (0.2 + 0.05 * (i % 2)))], color, h * 0.012)
	for i: int in 3:
		_eye(c + Vector2(h * (0.03 + i * 0.05), -h * 0.02 + h * 0.02 * (i % 2)), h * 0.017, toward, blink)


## Where a part draws, on top of the walker's own place.
func get_draw_at(p: Vector2, s: Vector2) -> Transform2D:
	return _base * Transform2D(0.0, s, 0.0, p)


## A long back rolling through the mist.
func _hump(h: float, t: float) -> void:
	var pts: PackedVector2Array = []
	for i: int in 25:
		var k: float = i / 24.0
		var x: float = lerpf(-1.1, 1.1, k) * h
		pts.append(Vector2(x, -maxf(0.0, sin(k * PI)) * h * (0.3 + 0.16 * sin(k * 13.0 - t * 1.6)) + h * 0.03))
	for i: int in 24:
		draw_colored_polygon([pts[i], pts[i + 1], Vector2(pts[i + 1].x, h * 0.05), Vector2(pts[i].x, h * 0.05)], color)
		if i % 2 == 0 and i > 2 and i < 22:  # a row of fins
			draw_colored_polygon([pts[i] + Vector2(0, 3), pts[i] + Vector2(-h * 0.05, -h * 0.13), pts[i + 1] + Vector2(0, 3)], color)


## Pillar legs and a long neck, with a small head that sweeps about.
func _neck(h: float, t: float, toward: Vector2, blink: float) -> void:
	for i: int in 4:
		var x: float = (-0.24 + i * 0.13) * h
		var swing: float = sin(t * 1.5 + i * PI * 0.5) * h * 0.035
		draw_line(Vector2(x, -h * 0.4), Vector2(x + swing, 0), color, h * 0.065)
	draw_set_transform_matrix(get_draw_at(Vector2(-h * 0.05, -h * 0.44), Vector2(1.5, 0.85)))
	draw_circle(Vector2.ZERO, h * 0.2, color)
	draw_set_transform_matrix(get_draw_at(Vector2.ZERO, Vector2.ONE))
	var p: Vector2 = Vector2(h * 0.16, -h * 0.5)
	var a: float = -PI * 0.34 + sin(t * 0.5) * 0.18
	var line: PackedVector2Array = [p]
	for i: int in 9:
		p += Vector2.from_angle(a) * h * 0.075
		a += 0.05 + sin(t * 0.7) * 0.06
		line.append(p)
	draw_polyline(line, color, h * 0.05)
	draw_circle(p, h * 0.05, color)
	draw_line(p, p + Vector2(h * 0.09, h * 0.02), color, h * 0.045)
	draw_line(Vector2(-h * 0.3, -h * 0.45), Vector2(-h * 0.62, -h * 0.3 + sin(t) * h * 0.03), color, h * 0.04)
	for i: int in 6:  # moss hanging off it
		var x: float = lerpf(-0.28, 0.16, i / 5.0) * h
		draw_line(Vector2(x, -h * 0.36), Vector2(x, -h * (0.2 + 0.04 * (i % 3))), color, h * 0.014)
	_eye(p + Vector2(h * 0.015, -h * 0.012), h * 0.016, toward, blink)


## A bell that floats, trailing arms and a light.
func _lantern(h: float, t: float) -> void:
	var c: Vector2 = Vector2(0, -h * 0.75 + sin(t * 0.9) * h * 0.06)
	var beat: float = 1.0 + sin(t * 1.8) * 0.08
	var bell: PackedVector2Array = []
	for i: int in 13:
		bell.append(c + Vector2(cos(PI + PI * i / 12.0) * h * 0.17 * beat, sin(PI + PI * i / 12.0) * h * 0.2 / beat))
	draw_colored_polygon(bell, color)
	for i: int in 5:
		var line: PackedVector2Array = []
		for j: int in 8:
			line.append(c + Vector2((i - 2) * h * 0.06 + sin(t * 1.3 + j * 0.7 + i) * h * 0.012 * j, j * h * 0.06))
		draw_polyline(line, color, h * 0.012)
	draw_circle(c + Vector2(0, -h * 0.06), h * 0.055, Color(eyes, 0.35))
	draw_circle(c + Vector2(0, -h * 0.06), h * 0.032, eyes)
