@tool
class_name LinkRouter
extends RefCounted
## Routes the World tab's passage curves (map units, no nodes). Each end of a link sits on one side
## of its room's box, at its door's projection onto that side (so the dotted leader from door to
## side is straight and square to it). All 16 side pairs are scored and the cheapest wins:
##   curve length + LEADER_WEIGHT × the two leaders
##   + CROSS_PENALTY for each box the curve passes through (its own two rooms too: once out, a
##     curve must not go back in; the leaders are exempt)
##   + LABEL_PENALTY for each other room's name tab it passes through
##   + AWAY_PENALTY for each end whose side faces away from the other end
## The curve is a cubic leaving each side straight out, handles clamp(0.4 × anchor distance,
## HANDLE_MIN, HANDLE_MAX) (shorter for ends that face each other, so close rooms get short
## curves, not loops).

enum Side { LEFT, RIGHT, TOP, BOTTOM }

const NORMALS: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
const LEADER_WEIGHT: float = 0.25
const CROSS_PENALTY: float = 100000.0
const LABEL_PENALTY: float = 150.0
const AWAY_PENALTY: float = 400.0
const HANDLE_MIN: float = 24.0
const HANDLE_MAX: float = 200.0
const SAMPLES: int = 32
## Boxes are grown by this much for the crossing test.
const MARGIN: float = 4.0
## Near its own anchor a curve may sit inside its own room's grown box (it starts on the side).
const OWN_SKIP: float = MARGIN * 3.0
## Anchors on the same side closer than this are spread apart.
const SPREAD: float = 8.0


## A side's anchor for a door: the door's projection onto that side of the box.
static func anchor(box: Rect2, door: Vector2, side: int) -> Vector2:
	var x: float = clampf(door.x, box.position.x, box.end.x)
	var y: float = clampf(door.y, box.position.y, box.end.y)
	match side:
		Side.LEFT: return Vector2(box.position.x, y)
		Side.RIGHT: return Vector2(box.end.x, y)
		Side.TOP: return Vector2(x, box.position.y)
		_: return Vector2(x, box.end.y)


## The cubic's four points from anchors and their sides' outward normals.
static func controls(a: Vector2, a_out: Vector2, b: Vector2, b_out: Vector2) -> PackedVector2Array:
	var d: float = a.distance_to(b)
	var k: float = clampf(d * 0.4, HANDLE_MIN, HANDLE_MAX)
	if a_out.dot(b - a) > 0.0 and b_out.dot(a - b) > 0.0:  # facing: never overshoot each other
		k = minf(k, d * 0.4)
	return PackedVector2Array([a, a + a_out * k, b + b_out * k, b])


static func sample(c: PackedVector2Array, n: int = SAMPLES) -> PackedVector2Array:
	var pts: PackedVector2Array = []
	pts.resize(n + 1)
	for i: int in n + 1:
		pts[i] = c[0].bezier_interpolate(c[1], c[2], c[3], float(i) / n)
	return pts


static func length(pts: PackedVector2Array) -> float:
	var l: float = 0.0
	for i: int in range(1, pts.size()):
		l += pts[i - 1].distance_to(pts[i])
	return l


## Whether segment a–b touches rect r (Liang–Barsky).
static func segment_hits_rect(a: Vector2, b: Vector2, r: Rect2) -> bool:
	var d: Vector2 = b - a
	var t0: float = 0.0
	var t1: float = 1.0
	var ps: Array[float] = [-d.x, d.x, -d.y, d.y]
	var qs: Array[float] = [a.x - r.position.x, r.end.x - a.x, a.y - r.position.y, r.end.y - a.y]
	for i: int in 4:
		if is_zero_approx(ps[i]):
			if qs[i] < 0.0:
				return false
			continue
		var t: float = qs[i] / ps[i]
		if ps[i] < 0.0:
			t0 = maxf(t0, t)
		else:
			t1 = minf(t1, t)
		if t0 > t1:
			return false
	return true


## Whether the sampled curve passes through r. Samples within `skip` of `near` don't count (a
## curve starts on its own room's side, inside that room's grown box).
static func path_hits_rect(pts: PackedVector2Array, r: Rect2, near: Vector2 = Vector2.INF, skip: float = 0.0) -> bool:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return false
	var bound: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		bound = bound.expand(p)
	if not bound.grow(0.01).intersects(r, true):
		return false
	for i: int in range(1, pts.size()):
		if skip > 0.0 and (pts[i - 1].distance_to(near) < skip or pts[i].distance_to(near) < skip):
			continue
		if segment_hits_rect(pts[i - 1], pts[i], r):
			return true
	return false


## The cheapest route between door `a_door` in `a_box` and `b_door` in `b_box`.
## `boxes`: the other rooms' boxes; `labels`: the other rooms' name tabs (all in map units).
## Returns { a, a_out, a_side, b, b_out, b_side, points (the cubic's 4), score, crossings }.
static func route(a_box: Rect2, a_door: Vector2, b_box: Rect2, b_door: Vector2,
		boxes: Array[Rect2] = [], labels: Array[Rect2] = []) -> Dictionary:
	var cands: Array[Dictionary] = []
	for sa: int in 4:
		var a: Vector2 = anchor(a_box, a_door, sa)
		for sb: int in 4:
			var b: Vector2 = anchor(b_box, b_door, sb)
			var c: PackedVector2Array = controls(a, NORMALS[sa], b, NORMALS[sb])
			var pts: PackedVector2Array = sample(c)
			var base: float = length(pts) + LEADER_WEIGHT * (a_door.distance_to(a) + b_door.distance_to(b))
			if NORMALS[sa].dot(b - a) < -0.001:
				base += AWAY_PENALTY
			if NORMALS[sb].dot(a - b) < -0.001:
				base += AWAY_PENALTY
			cands.append({ "a": a, "a_out": NORMALS[sa], "a_side": sa, "b": b, "b_out": NORMALS[sb],
				"b_side": sb, "points": c, "pts": pts, "base": base })
	cands.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.base < y.base)
	var best: Dictionary = {}
	for cand: Dictionary in cands:
		if not best.is_empty() and cand.base >= best.score:
			break  # crossings only add: nothing after this can win
		var pts: PackedVector2Array = cand.pts
		var hits: int = 0
		if path_hits_rect(pts, a_box.grow(MARGIN), cand.a, OWN_SKIP):
			hits += 1
		if path_hits_rect(pts, b_box.grow(MARGIN), cand.b, OWN_SKIP):
			hits += 1
		for r: Rect2 in boxes:
			if path_hits_rect(pts, r.grow(MARGIN)):
				hits += 1
		var tabs: int = 0
		for r: Rect2 in labels:
			if path_hits_rect(pts, r):
				tabs += 1
		cand.crossings = hits
		cand.score = cand.base + CROSS_PENALTY * hits + LABEL_PENALTY * tabs
		if best.is_empty() or cand.score < best.score:
			best = cand
	best.erase("pts")
	best.erase("base")
	return best


## Routes every link and spreads anchors that crowd one side. `links`: { a (box index), a_door,
## b (box index), b_door }; `boxes` and `labels` (an empty Rect2 for a room whose name sits inside
## its box) by room index. Returns one route per link (see route()), in the same order.
static func route_all(links: Array[Dictionary], boxes: Array[Rect2], labels: Array[Rect2]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: Dictionary in links:
		var others: Array[Rect2] = []
		var tabs: Array[Rect2] = []
		for i: int in boxes.size():
			if i != l.a and i != l.b:
				others.append(boxes[i])
				if i < labels.size() and labels[i].has_area():
					tabs.append(labels[i])
		out.append(route(boxes[l.a], l.a_door, boxes[l.b], l.b_door, others, tabs))
	spread(out, links, boxes)
	return out


## Anchors on the same side of a room closer than SPREAD are pushed apart along it (ordered by
## where their other ends lie, so the curves don't cross as they leave). Rebuilds the cubics.
static func spread(routes: Array[Dictionary], links: Array[Dictionary], boxes: Array[Rect2]) -> void:
	var groups: Dictionary = {}  ## box index × 4 + side → [[route index, "a" or "b"], …]
	for i: int in routes.size():
		for e: String in ["a", "b"]:
			var key: int = int(links[i][e]) * 4 + int(routes[i][e + "_side"])
			if not groups.has(key):
				groups[key] = []
			groups[key].append([i, e])
	var moved: Dictionary = {}
	for key: int in groups:
		var ends: Array = groups[key]
		if ends.size() < 2:
			continue
		var box: Rect2 = boxes[int(key / 4.0)]
		var side: int = key % 4
		var axis: int = 1 if side == Side.LEFT or side == Side.RIGHT else 0  # along the side
		var lo: float = box.position[axis]
		var hi: float = box.end[axis]
		ends.sort_custom(func(x: Array, y: Array) -> bool:
			var px: float = (routes[x[0]][x[1]] as Vector2)[axis]
			var py: float = (routes[y[0]][y[1]] as Vector2)[axis]
			if absf(px - py) > 0.001:
				return px < py
			return (routes[x[0]]["b" if x[1] == "a" else "a"] as Vector2)[axis] < (routes[y[0]]["b" if y[1] == "a" else "a"] as Vector2)[axis])
		var at: Array[float] = []
		for en: Array in ends:
			at.append((routes[en[0]][en[1]] as Vector2)[axis])
		var before: Array[float] = at.duplicate()
		for j: int in range(1, at.size()):
			at[j] = maxf(at[j], at[j - 1] + SPREAD)
		var over: float = at[at.size() - 1] - hi
		if over > 0.0:  # ran off the end: slide back, but not past the start
			for j: int in at.size():
				at[j] = maxf(at[j] - over, lo)
		for j: int in at.size():
			if not is_equal_approx(at[j], before[j]):
				var p: Vector2 = routes[ends[j][0]][ends[j][1]]
				p[axis] = at[j]
				routes[ends[j][0]][ends[j][1]] = p
				moved[ends[j][0]] = true
	for i: int in moved:
		var r: Dictionary = routes[i]
		r.points = controls(r.a, r.a_out, r.b, r.b_out)
