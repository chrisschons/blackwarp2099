class_name QuillLine
extends Node2D
## The Quill's ink (behaviours/specials/quill.gd): first the line you're drawing as you charge, with its loops
## swelling to the size their warps will be; then, lit, a line that burns from its start to its end and hurts
## each enemy on it once. A child of Zones, so it goes with the area.

const EVERY_PX: float = 14.0
## Longer than this between two points: the room went round. Not a line.
const BREAK: float = 200.0
const INK: Color = Color("#0b0a12")
## The line is gone if nobody has written to it for this many ticks (its Heavy was swapped out).
const LEFT: int = 3

var by: QuillBehaviour
## The pieces of the line, oldest first (each loop that closed took its part out), and the loops.
var bits: Array[PackedVector2Array] = []
var loops: Array[PackedVector2Array] = []
var _nib: Vector2
var _snap: int = -1  ## where the last piece would close if you let go now (snaps)
var _c: float = 0.0
var _idle: int = 0
var _lit: bool = false
var _t: float = 0.0
var _damage: float = 0.0
var _source: HitSource
var _hit: Array[Enemy] = []


func _ready() -> void:
	add_to_group(AtmosphereDef.GLOW)
	if _lit and not bits.is_empty():
		Sfx.play(&"release_full", bits[0][0] + position)


static func length(of: Array[PackedVector2Array]) -> float:
	var sum: float = 0.0
	for p: PackedVector2Array in of:
		for i: int in range(1, p.size()):
			var d: float = p[i].distance_to(p[i - 1])
			sum += d if d < BREAK else 0.0
	return sum


## You're here now, at strength c.
func write(at: Vector2, c: float) -> void:
	_idle = 0
	_c = c
	_nib = at
	if bits.is_empty() or bits[-1][-1].distance_to(at) > BREAK:
		bits.append(PackedVector2Array([at]))
		return
	if bits[-1][-1].distance_to(at) < EVERY_PX:
		return
	bits[-1].append(at)
	var from: int = ScribeBrain.closes(bits[-1], by.loop_area)
	if from >= 0:
		loops.append(bits[-1].slice(from))
		if loops.size() > by.loops_max:
			loops.pop_front()
		bits[-1] = bits[-1].slice(0, from + 1)
		bits.append(PackedVector2Array([at]))
		Sfx.play(&"tear", at)
	while length(bits) > by.longest:
		bits[0].remove_at(0)
		if bits[0].is_empty():
			bits.pop_front()
	_snap = snaps(bits[-1], by.snap, by.loop_area)


## You're letting go: a loop that's nearly there closes by itself.
func finish() -> void:
	if _snap < 0:
		return
	loops.append(bits[-1].slice(_snap))
	if loops.size() > by.loops_max:
		loops.pop_front()
	bits[-1] = bits[-1].slice(0, _snap + 1)
	_snap = -1


## The first point of a line that its end is near enough to for a loop of `least` px² or more: the gap is at
## most `share` of the way round from there. −1: there is none.
static func snaps(line: PackedVector2Array, share: float, least: float) -> int:
	var round_: float = length([line] as Array[PackedVector2Array])
	for i: int in line.size() - 3:
		if i > 0:
			round_ -= line[i].distance_to(line[i - 1])
		if line[i].distance_to(line[-1]) <= share * round_ and WarpAnomaly.area(line.slice(i)) >= least:
			return i
	return -1


## Set it off.
func light(damage: float, source: HitSource) -> void:
	_lit = true
	_damage = damage
	_source = source


func _points() -> int:
	var n: int = 0
	for p: PackedVector2Array in bits:
		n += p.size()
	return n


func _physics_process(delta: float) -> void:
	var combat: Combat = Combat.current
	if combat == null or Combat.frozen():
		return
	_t += delta
	queue_redraw()
	if not _lit:
		_idle += 1
		if _idle > LEFT:
			queue_free()
		return
	if _t >= by.runs + by.burns:
		queue_free()
		return
	var on: Vector2i = ScribeBrain.burning(_points(), _t, by.runs, by.burns)
	var k: int = 0
	for p: PackedVector2Array in bits:
		for i: int in p.size():
			if k >= on.x and k < on.y:
				_burn(combat, p[i] + position, p[mini(i + 1, p.size() - 1)] + position)
			k += 1


func _burn(combat: Combat, a: Vector2, b: Vector2) -> void:
	for e: Enemy in combat.enemies.duplicate():
		if not is_instance_valid(e) or not e.alive() or _hit.has(e) or not touches(e, a, b, by.width):
			continue
		_hit.append(e)
		var dir: Vector2 = (b - a).normalized() if a != b else Vector2.UP
		combat.damage_enemy(e, _damage * Combat.damage_scale(), dir, by.knock, 1.0, 0.0, false, _source)


## Is any part of `e` within `reach` of the line from a to b?
static func touches(e: Enemy, a: Vector2, b: Vector2, reach: float) -> bool:
	if Geometry2D.get_closest_point_to_segment(e.position, a, b).distance_to(e.position) <= reach + e.def.radius:
		return true
	for i: int in e.parts.size():
		if Geometry2D.get_closest_point_to_segment(e.parts[i], a, b).distance_to(e.parts[i]) <= reach + e.part_radius[i]:
			return true
	return false


func _draw() -> void:
	if by == null:
		return
	if _lit:
		_draw_burning()
		return
	for p: PackedVector2Array in bits:
		var line: PackedVector2Array = p.duplicate()
		if p == bits[-1] and line[-1].distance_to(_nib) > 0.5:
			line.append(_nib)
		_draw_ink(line)
	if _snap >= 0:  # it would close here
		draw_dashed_line(_nib, bits[-1][_snap], INK, 7.0, 12.0)
		draw_dashed_line(_nib, bits[-1][_snap], by.color, 3.0, 12.0)
	for loop: PackedVector2Array in loops:
		var middle: Vector2 = WarpAnomaly.middle(loop)
		var k: float = by.warp_radius(loop, _c) / maxf(1.0, QuillWarp.size_of(loop))
		var out: PackedVector2Array = []  # as big as its warp would be now
		for q: Vector2 in loop:
			out.append(middle + (q - middle) * k * (1.0 + 0.02 * sin(_t * 9.0 + q.x * 0.1)))
		out.append(out[0])
		draw_colored_polygon(Geometry2D.convex_hull(out), Color(INK, 0.45))
		_draw_ink(out)


func _draw_ink(line: PackedVector2Array) -> void:
	if line.size() < 2:
		return
	draw_polyline(line, by.color, 11.0)
	draw_polyline(line, INK, 7.0)


func _draw_burning() -> void:
	var on: Vector2i = ScribeBrain.burning(_points(), _t, by.runs, by.burns)
	var k: int = 0
	for p: PackedVector2Array in bits:
		var fire: PackedVector2Array = []
		var rest: PackedVector2Array = []
		for i: int in p.size():
			if k >= on.x and k <= on.y:
				fire.append(p[i])
			if k >= on.y:
				rest.append(p[i])
			k += 1
		_draw_ink(rest)
		if fire.size() < 2:
			continue
		for layer: Array in [[1.0, 6.0, INK], [1.0, 2.0, by.color], [0.45, 0.0, Color.WHITE]]:
			_ribbon(fire, layer[0], layer[1], layer[2])


func _ribbon(pts: PackedVector2Array, share: float, edge: float, col: Color) -> void:
	var a: Vector2
	var b: Vector2
	var n: int = pts.size() - 1
	for i: int in n + 1:
		var side: Vector2 = (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).orthogonal().normalized()
		side *= by.width * share * minf(1.0, 2.2 * minf(i + 0.4, n - i + 0.4) / maxf(1.0, n)) * (1.0 + 0.22 * sin(i * 2.4 + _t * 50.0)) + edge
		if i > 0:
			draw_primitive([a, pts[i] + side, pts[i] - side, b], [col], [])
		a = pts[i] + side
		b = pts[i] - side
