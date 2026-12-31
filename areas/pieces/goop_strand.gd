@tool
class_name GoopStrand
extends Node2D
## Long strands of goop hanging from the node's position, `count` of them across `spread`. You can fly
## through: they cling, stretch along with you and **slow you down** while you're in them, then swing back.
## Some reach the floor and hold on there (`held`). Shots go through; blasts swing them.

const LINKS: int = 14
const GRAVITY: float = 900.0
const TICK: float = 1.0 / 60.0

@export_range(1, 12) var count: int = 4:
	set(v):
		count = v
		_make()
@export_range(0, 2000, 10, "suffix:px") var spread: float = 260.0:
	set(v):
		spread = v
		_make()
@export_range(40, 3000, 10, "suffix:px") var length: float = 700.0:
	set(v):
		length = v
		_make()
## At its thickest (the top).
@export_range(4, 200, 1, "suffix:px") var width: float = 46.0:
	set(v):
		width = v
		_make()
## The share of strands stuck to the floor at `length`.
@export_range(0, 1, 0.05) var held: float = 0.4:
	set(v):
		held = v
		_make()
@export var seed: int = 1:
	set(v):
		seed = v
		_make()
## Your speed inside one, as a share. Two at once don't add up.
@export_range(0.1, 1, 0.05) var slow: float = 0.35
@export_group("Look")
@export var color: Color = Color("#ff6fb8")
@export var shine: Color = Color("#ffd9ee")

var strands: Array[Dictionary] = []  ## { at, was: joints now and a step ago; long, wide, held, foot }
var _acc: float = 0.0
var _t: float = 0.0


func _ready() -> void:
	_make()
	if not Engine.is_editor_hint() and Combat.current != null:
		Combat.current.blasted.connect(_on_blast)


func _make() -> void:
	if not is_node_ready():
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	strands.clear()
	for i: int in count:
		var stuck: bool = rng.randf() < held
		var long: float = length * (1.0 if stuck else rng.randf_range(0.45, 0.95))
		var top: Vector2 = Vector2((0.0 if count == 1 else (float(i) / (count - 1) - 0.5) * spread) + rng.randf_range(-0.3, 0.3) * spread / maxi(1, count), 0.0)
		var at: PackedVector2Array = []
		for j: int in LINKS + 1:
			at.append(top + Vector2(0, long * j / LINKS))
		strands.append({ "at": at, "was": at.duplicate(), "long": long, "wide": width * rng.randf_range(0.6, 1.0), "held": stuck,
			"foot": at[LINKS], "phase": rng.randf() * TAU })
	queue_redraw()


func box() -> Rect2:
	return Rect2(-spread * 0.5 - 200.0, -20.0, spread + 400.0, length + 200.0)


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint() or Combat.current == null or Combat.current.player == null or Combat.frozen():
		return
	var a: Area = Area.current(self)
	if a != null and not (global_transform * box()).intersects(a.view_rect()):
		return
	var p: Player = Combat.current.player
	var you: Vector2 = to_local(p.global_position)
	var reach: float = p.radius() + width * 0.5
	_t += delta
	_acc = minf(_acc + delta, TICK * 4.0)
	while _acc >= TICK:
		_acc -= TICK
		for s: Dictionary in strands:
			if step(s, you, p.velocity, reach, _t):
				p.mire(slow)
	queue_redraw()


## One step of a strand (gravity, you dragging it, its links pulling back). Whether you're in it.
static func step(s: Dictionary, you: Vector2, moving: Vector2, reach: float, t: float) -> bool:
	var at: PackedVector2Array = s.at
	var was: PackedVector2Array = s.was
	var link: float = float(s.long) / LINKS
	var touched: bool = false
	for j: int in range(1, LINKS + 1):
		var now: Vector2 = at[j]
		var v: Vector2 = (now - was[j]) * 0.965
		v.y += GRAVITY * TICK * TICK
		v.x += sin(t * 0.9 + float(s.phase) + j * 0.25) * 0.012
		var d: float = Geometry2D.get_closest_point_to_segment(you, at[j - 1], now).distance_to(you)
		if d < reach:
			touched = true
			v = v.lerp(moving * TICK, 0.55 * (1.0 - d / reach) + 0.2)  # it clings
		was[j] = now
		at[j] = now + v
	var last: int = LINKS if s.held else LINKS + 1
	for k: int in 3:
		if s.held:
			at[LINKS] = s.foot
		for j: int in range(1, LINKS + 1):
			var to: Vector2 = at[j] - at[j - 1]
			var off: float = to.length() - link
			if off <= 0.0 and s.held:
				continue
			var fix: Vector2 = to.normalized() * off * 0.5 * 0.9  # (soft: it stretches)
			if j > 1:
				at[j - 1] += fix
			if j < last:
				at[j] -= fix * (1.0 if j > 1 else 2.0)
	s.at = at
	s.was = was
	return touched


func _on_blast(p: Vector2, radius: float) -> void:
	var c: Vector2 = to_local(p)
	for s: Dictionary in strands:
		var was: PackedVector2Array = s.was
		for j: int in range(1, LINKS + 1):
			var to: Vector2 = s.at[j] - c
			var k: float = 1.0 - to.length() / (radius * 2.0 + 80.0)
			if k > 0.0:
				was[j] -= to.normalized() * k * 14.0
		s.was = was


## How thick it is `k` of the way down: thick at the root, thin, then a drop (or a foot, where it holds on).
static func thick(k: float, stuck: bool) -> float:
	var top: float = 0.24 + 0.76 * pow(1.0 - k, 3.0)
	if stuck:
		return maxf(top, 0.24 + 0.76 * pow(k, 4.0))
	return maxf(top, 0.24 + 0.4 * exp(-pow((k - 0.95) / 0.07, 2.0)))


func _draw() -> void:
	for s: Dictionary in strands:
		var at: PackedVector2Array = s.at
		var fine: PackedVector2Array = []
		for j: int in LINKS:  # (smoothed)
			for q: int in 2:
				fine.append(at[j].cubic_interpolate(at[j + 1], at[maxi(0, j - 1)], at[mini(LINKS, j + 2)], q / 2.0))
		fine.append(at[LINKS])
		_ribbon(fine, s)
		if not s.held:
			var r: float = float(s.wide) * 0.42
			draw_circle(at[LINKS], r + 5.0, InkPen.INK)
			draw_circle(at[LINKS], r, color)
			draw_circle(at[LINKS] + Vector2(-0.35, -0.3) * r, r * 0.26, shine)


## The outline, the goop and its shine: three bands along one line.
func _ribbon(line: PackedVector2Array, s: Dictionary) -> void:
	var n: int = line.size()
	var ids: PackedInt32Array = []
	var bands: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array(), PackedVector2Array()]
	for i: int in n:
		var side: Vector2 = (line[mini(i + 1, n - 1)] - line[maxi(i - 1, 0)]).normalized().orthogonal()
		var half: float = float(s.wide) * 0.5 * thick(float(i) / (n - 1), s.held)
		bands[0].append(line[i] + side * (half + 5.0))
		bands[0].append(line[i] - side * (half + 5.0))
		bands[1].append(line[i] + side * half)
		bands[1].append(line[i] - side * half)
		bands[2].append(line[i] + side * half * 0.68)
		bands[2].append(line[i] + side * half * 0.28)
		if i > 0:
			var b: int = i * 2
			ids.append_array([b - 2, b - 1, b, b - 1, b + 1, b])
	for k: int in 3:
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), ids, bands[k], PackedColorArray([[InkPen.INK, color, shine][k]]))
