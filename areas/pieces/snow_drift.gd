@tool
class_name SnowDrift
extends Node2D
## A snow drift you can plough through: flying into it cuts a trench and throws snow, shots punch holes,
## blasts blow craters, steep sides slide, and it slowly fills up again. Soft: it never stops you.
##
## Make it a child of the terrain it lies on (an AreaShape or another Polygon2D); it runs from the node's
## position `width` to the right and follows the ground there. (Sand, ash or leaves: change the colours.)

## Room between its columns (px).
const STEP: float = 6.0
const TICK: float = 1.0 / 60.0
## How many columns wide a bank of pushed snow is.
const BANK: int = 12

@export_range(40, 4000, 10, "suffix:px") var width: float = 400.0:
	set(v):
		width = v
		_rebuild()
## How deep it is at its deepest.
@export_range(4, 300, 1, "suffix:px") var depth: float = 60.0:
	set(v):
		depth = v
		_rebuild()
@export var seed: int = 1:
	set(v):
		seed = v
		_rebuild()
@export_group("Feel")
## The steepest it lies before it slides (height per width).
@export_range(0.1, 3, 0.05) var steepest: float = 0.95
## How much of what you push aside piles up next to the trench (the rest flies off).
@export_range(0, 1, 0.05) var pile: float = 0.55
## How far above its own shape it can pile up (share of `depth`); what doesn't fit flies off.
@export_range(0, 1, 0.01) var pile_high: float = 0.12
## How fast it fills up again (px per second), and how long after the last hit that starts.
@export_range(0, 60, 0.5, "suffix:px/s") var refill: float = 9.0
@export_range(0, 60, 0.5, "suffix:s") var refill_after: float = 3.5
## Half your height, where you cut into it.
@export_range(4, 80, 1, "suffix:px") var body: float = 26.0
@export_group("Look")
@export var color: Color = Color("#f4f8ff"):
	set(v):
		color = v
		queue_redraw()
@export var shade: Color = Color("#9fc3ea"):
	set(v):
		shade = v
		queue_redraw()
## Thrown up as it's hit.
@export var puff: EffectDef

var ground: PackedFloat32Array = []  ## the terrain's height under each column (its own space, y down)
var rest: PackedFloat32Array = []  ## how deep each column wants to be
var snow: PackedFloat32Array = []  ## how deep each is
var _quiet: float = 0.0  ## seconds since something last touched it
var _acc: float = 0.0
var _moving: bool = false
var _puff_wait: float = 0.0
var _dots: Array[Vector3] = []  ## halftone dots: x, depth under the surface, radius


func _ready() -> void:
	_rebuild()
	set_physics_process(not Engine.is_editor_hint())
	if not Engine.is_editor_hint() and Combat.current != null:
		Combat.current.blasted.connect(func(p: Vector2, r: float) -> void: crater(to_local(p), r))


func _rebuild() -> void:
	if not is_node_ready():
		return
	var n: int = maxi(3, int(width / STEP) + 1)
	ground.resize(n)
	rest.resize(n)
	var poly: PackedVector2Array = transform.affine_inverse() * (get_parent() as Polygon2D).polygon if get_parent() is Polygon2D else PackedVector2Array()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed
	var a: float = rng.randf() * TAU
	var b: float = rng.randf() * TAU
	for i: int in n:
		var k: float = float(i) / (n - 1)
		ground[i] = top_of(poly, i * STEP)
		rest[i] = depth * pow(sin(PI * k), 0.8) * (0.72 + 0.18 * sin(a + k * 7.0) + 0.1 * sin(b + k * 17.0))
	snow = rest.duplicate()
	_dots.clear()
	for i: int in int(width * depth / 260.0):
		_dots.append(Vector3(rng.randf() * width, rng.randf(), rng.randf_range(0.8, 2.6)))
	queue_redraw()


## The highest edge of an outline at `x` (0 when there's none).
static func top_of(poly: PackedVector2Array, x: float) -> float:
	var best: float = INF
	for i: int in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		if (p.x <= x) != (q.x <= x):
			best = minf(best, p.y + (q.y - p.y) * (x - p.x) / (q.x - p.x))
	return best if best < INF else 0.0


## Its top at column `i` (y, its own space).
func top(i: int) -> float:
	return ground[i] - snow[i]


## Cuts a round hole (centre, radius) out of the columns. Returns how much came out (px² / STEP).
static func cut(under: PackedFloat32Array, deep: PackedFloat32Array, c: Vector2, r: float) -> float:
	var out: float = 0.0
	for i: int in range(maxi(0, ceili((c.x - r) / STEP)), mini(deep.size() - 1, floori((c.x + r) / STEP)) + 1):
		var dx: float = i * STEP - c.x
		var floor_y: float = c.y + sqrt(maxf(0.0, r * r - dx * dx))  # the hole's bottom here
		if under[i] - deep[i] >= floor_y:
			continue  # it passes over
		var left: float = maxf(0.0, under[i] - floor_y)
		out += deep[i] - left
		deep[i] = left
	return out


## Piles `amount` up beside `x`, `way` (-1, 1) of it, or both sides (0): a low, wide bank, thinner further out.
func heap(x: float, reach: float, way: float, amount: float) -> void:
	var sides: Array = [signf(way)] if way != 0.0 else [-1.0, 1.0]
	for s: float in sides:
		var at: int = roundi((x + s * reach) / STEP)
		for j: int in BANK:
			var i: int = at + int(s) * j
			if i > 0 and i < snow.size() - 1:
				var more: float = amount / sides.size() * 2.0 * (BANK - j) / (BANK * (BANK + 1))
				snow[i] = maxf(snow[i], minf(snow[i] + more, rest[i] + depth * pile_high))


## One pass of sliding: neighbours steeper than `steep` even out. Returns whether anything moved.
static func slide(under: PackedFloat32Array, deep: PackedFloat32Array, steep: float) -> bool:
	var moved: bool = false
	var most: float = steep * STEP
	for i: int in deep.size() - 1:
		var step: float = (under[i + 1] - deep[i + 1]) - (under[i] - deep[i])  # above 0: i is higher
		if absf(step) <= most + 0.05:
			continue
		var from: int = i if step > 0.0 else i + 1
		var give: float = minf((absf(step) - most) * 0.4, deep[from])
		if give <= 0.02:
			continue
		deep[from] -= give
		deep[i + 1 if from == i else i] += give
		moved = true
	return moved


func bounds() -> Rect2:
	var lo: float = INF
	var hi: float = -INF
	for i: int in ground.size():
		lo = minf(lo, ground[i] - snow[i])
		hi = maxf(hi, ground[i])
	return Rect2(0.0, lo, width, hi - lo)


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	_quiet += delta
	_puff_wait -= delta
	var box: Rect2 = bounds()
	var p: Vector2 = to_local(combat.player.global_position)
	if box.grow(body).has_point(p):
		var v: Vector2 = combat.player.velocity
		var out: float = cut(ground, snow, p, body)
		if out > 0.5:
			heap(p.x, body + STEP, v.x, out * pile)
			_hit(p + Vector2(0, body * 0.6), (Vector2(v.x * 0.5, -absf(v.length())) if v.length() > 10.0 else Vector2.UP), clampf(out / 60.0 + v.length() / 900.0, 0.3, 1.6), 0.05)
	if combat.bullets.count() > 0:
		for q: Vector2 in combat.bullets.inside(global_transform * box):
			var l: Vector2 = to_local(q)
			if cut(ground, snow, l, 11.0) > 1.0:
				_hit(l, Vector2.UP, 0.45, 0.04)
	_acc = minf(_acc + delta, 0.1)
	while _acc >= TICK:
		_acc -= TICK
		if _moving:
			_moving = slide(ground, snow, steepest)
			slide(ground, snow, steepest)
			queue_redraw()
		if refill > 0.0 and _quiet > refill_after:
			_fill(TICK * refill)


func _fill(amount: float) -> void:
	var changed: bool = false
	for i: int in snow.size():
		if absf(snow[i] - rest[i]) > 0.05:
			snow[i] = move_toward(snow[i], rest[i], amount)
			changed = true
	if changed:
		queue_redraw()


## A blast at `p` (its own space).
func crater(p: Vector2, radius: float) -> void:
	var out: float = cut(ground, snow, p, radius * 0.8)
	if out <= 0.0:
		return
	heap(p.x, radius * 0.8, 0.0, out * pile * 0.5)
	for i: int in 3:
		_puff_wait = 0.0
		_hit(p + Vector2((i - 1) * radius * 0.5, 0), Vector2((i - 1) * 0.6, -1), 1.8, 0.0)


func _hit(at: Vector2, dir: Vector2, power: float, wait: float) -> void:
	_quiet = 0.0
	_moving = true
	queue_redraw()
	if puff != null and _puff_wait <= 0.0:
		_puff_wait = wait
		Combat.current.fx.play(puff, { "at": to_global(at), "dir": dir, "power": power, "color": color })


func _draw() -> void:
	var n: int = snow.size()
	if n < 3:
		return
	var v: PackedVector2Array = []
	var c: PackedColorArray = []
	var ids: PackedInt32Array = []
	var tops: PackedVector2Array = []
	for i: int in n:
		var x: float = i * STEP
		var s: float = snow[i]
		v.append_array([Vector2(x, ground[i] - s), Vector2(x, ground[i] - s * 0.35), Vector2(x, ground[i] + 5.0)])
		c.append_array([color, color, shade])
		tops.append(Vector2(x, ground[i] - s))
		if i > 0:
			var a: int = (i - 1) * 3
			ids.append_array([a, a + 3, a + 1, a + 3, a + 4, a + 1, a + 1, a + 4, a + 2, a + 4, a + 5, a + 2])
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), ids, v, c)
	for d: Vector3 in _dots:
		var i: int = clampi(int(d.x / STEP), 0, n - 1)
		if snow[i] > 8.0:
			draw_circle(Vector2(d.x, top(i) + snow[i] * (0.35 + 0.65 * d.y)), d.z * (0.5 + d.y), shade.darkened(0.25))
	draw_polyline(tops, InkPen.INK, 4.0)


func _get_configuration_warnings() -> PackedStringArray:
	return [] if get_parent() is Polygon2D else ["Make it a child of the terrain it lies on (an AreaShape or another Polygon2D)."]
