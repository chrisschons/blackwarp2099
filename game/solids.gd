@tool
class_name Solids
extends RefCounted
## The room's solid shapes as world-space polygons, for code that doesn't use physics bodies
## (bullets, enemies). Each polygon keeps its bounding box for a quick reject. `bake()` also makes
## a grid of solid cells, so a bullet's wall test is a single array lookup.

const CELL: float = 4.0  ## grid cell size in world units

## A looping area's size (plans/planet-core.md): points are wrapped into (0, 0)–wrap before the
## tests, so shots and the player hit the shapes from any copy. Shapes near an edge are added
## again shifted by the size (CoreField does), so a wrapped point near the seam still finds them.
## ZERO: no wrapping.
var wrap: Vector2 = Vector2.ZERO
var polys: Array[PackedVector2Array] = []
var boxes: Array[Rect2] = []
## Shapes that move (the planet core's tendril crossings): not in the baked grid, tested exactly,
## replaced whenever they move (set_live).
var live: Array[PackedVector2Array] = []
var live_boxes: Array[Rect2] = []
## The moving shapes by LIVE_CELL cell: Vector2i → PackedInt32Array of indices into `live`.
var _live_cells: Dictionary = {}
const LIVE_CELL: float = 256.0
var _grid: PackedByteArray = []
var _cols: int = 0
var _rows: int = 0


## The outlines' edges by EDGE_CELL cell (made by bake), so looking round a point doesn't walk every
## edge of a room-sized wall. Cell → [poly, edge, poly, edge, …].
const EDGE_CELL: float = 96.0
var _edges: Dictionary = {}


func add(poly: PackedVector2Array) -> void:
	_edges.clear()
	polys.append(poly)
	var box: Rect2 = Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		box = box.expand(p)
	boxes.append(box)


## Replaces the moving shapes (and buckets them by LIVE_CELL, so a test only looks at the few
## shapes near its point: every shot asks every frame).
func set_live(shapes: Array[PackedVector2Array]) -> void:
	live = shapes
	live_boxes.clear()
	_live_cells.clear()
	for i: int in shapes.size():
		var poly: PackedVector2Array = shapes[i]
		var box: Rect2 = Rect2(poly[0], Vector2.ZERO)
		for p: Vector2 in poly:
			box = box.expand(p)
		live_boxes.append(box)
		for y: int in range(floori(box.position.y / LIVE_CELL), floori(box.end.y / LIVE_CELL) + 1):
			for x: int in range(floori(box.position.x / LIVE_CELL), floori(box.end.x / LIVE_CELL) + 1):
				var key: Vector2i = Vector2i(x, y)
				if not _live_cells.has(key):
					_live_cells[key] = PackedInt32Array()
				var list: PackedInt32Array = _live_cells[key]
				list.append(i)
				_live_cells[key] = list


func _in_live(p: Vector2) -> bool:
	var list: Variant = _live_cells.get(Vector2i(floori(p.x / LIVE_CELL), floori(p.y / LIVE_CELL)))
	if list == null:
		return false
	for i: int in list as PackedInt32Array:
		if live_boxes[i].has_point(p) and Geometry2D.is_point_in_polygon(p, live[i]):
			return true
	return false


## Makes the solid-cell grid for a room of this size (cells whose centre is inside a shape).
func bake(size: Vector2) -> void:
	_bake_edges()
	_cols = ceili(size.x / CELL)
	_rows = ceili(size.y / CELL)
	_grid.resize(_cols * _rows)
	_grid.fill(0)
	for poly: PackedVector2Array in polys:  # row by row: where its edges cross the row's middle, filled in pairs
		var crossings: Dictionary = {}  # row → the x of each crossing
		for k: int in poly.size():
			var a: Vector2 = poly[k]
			var c: Vector2 = poly[(k + 1) % poly.size()]
			if a.y > c.y:
				var swap: Vector2 = a
				a = c
				c = swap
			var slope: float = (c.x - a.x) / (c.y - a.y) if c.y > a.y else 0.0
			for y: int in range(maxi(0, ceili(a.y / CELL - 0.5)), mini(_rows, ceili(c.y / CELL - 0.5))):
				if not crossings.has(y):
					crossings[y] = []
				(crossings[y] as Array).append(a.x + ((y + 0.5) * CELL - a.y) * slope)
		for y: int in crossings:
			var xs: Array = crossings[y]
			xs.sort()
			for k: int in range(0, xs.size() - 1, 2):
				for cell: int in range(y * _cols + clampi(ceili(xs[k] / CELL - 0.5), 0, _cols),
						y * _cols + clampi(ceili(xs[k + 1] / CELL - 0.5), 0, _cols)):
					_grid[cell] = 1


## Sorts every edge into the cells its box touches.
func _bake_edges() -> void:
	_edges.clear()
	for i: int in polys.size():
		var poly: PackedVector2Array = polys[i]
		for k: int in poly.size():
			var a: Vector2 = poly[k]
			var b: Vector2 = poly[(k + 1) % poly.size()]
			var box: Rect2 = Rect2(a, Vector2.ZERO).expand(b)
			for y: int in range(floori(box.position.y / EDGE_CELL), floori(box.end.y / EDGE_CELL) + 1):
				for x: int in range(floori(box.position.x / EDGE_CELL), floori(box.end.x / EDGE_CELL) + 1):
					var key: Vector2i = Vector2i(x, y)
					if not _edges.has(key):
						_edges[key] = PackedInt32Array()
					var list: PackedInt32Array = _edges[key]
					list.append(i)
					list.append(k)
					_edges[key] = list


## The nearest edge within max_d of p, from the cells round it: [poly, edge, point] or empty.
## `only`: of this shape.
func _near_edge(p: Vector2, max_d: float, only: int = -1) -> Array:
	var best: Array = []
	var best_d: float = max_d
	for y: int in range(floori((p.y - max_d) / EDGE_CELL), floori((p.y + max_d) / EDGE_CELL) + 1):
		for x: int in range(floori((p.x - max_d) / EDGE_CELL), floori((p.x + max_d) / EDGE_CELL) + 1):
			var list: Variant = _edges.get(Vector2i(x, y))
			if list == null:
				continue
			var ids: PackedInt32Array = list
			for j: int in range(0, ids.size(), 2):
				if only >= 0 and ids[j] != only:
					continue
				var poly: PackedVector2Array = polys[ids[j]]
				var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, poly[ids[j + 1]], poly[(ids[j + 1] + 1) % poly.size()])
				var d: float = p.distance_to(q)
				# (Two as near, at a corner: the first, as walking them in order would find.)
				if d < best_d or (d == best_d and not best.is_empty() \
						and (ids[j] < best[0] or (ids[j] == best[0] and ids[j + 1] < best[1]))):
					best_d = d
					best = [ids[j], ids[j + 1], q]
	return best


## Fast, to the nearest cell. Outside the room counts as clear. Not baked (the effect lab's
## ground): the exact test.
func has_point_fast(p: Vector2) -> bool:
	if wrap != Vector2.ZERO:
		p = Area.wrap_point(p, wrap)
	if not live.is_empty() and _in_live(p):
		return true
	if _cols == 0:
		return has_point(p)
	var x: int = int(p.x / CELL)
	var y: int = int(p.y / CELL)
	if p.x < 0.0 or p.y < 0.0 or x >= _cols or y >= _rows:
		return false
	return _grid[y * _cols + x] == 1


func has_point(p: Vector2) -> bool:
	if wrap != Vector2.ZERO:
		p = Area.wrap_point(p, wrap)
	if not live.is_empty() and _in_live(p):
		return true
	for i: int in polys.size():
		if boxes[i].has_point(p) and Geometry2D.is_point_in_polygon(p, polys[i]):
			return true
	return false


# ---------------- crawling along outlines (the Quake's ground run) ----------------

## The nearest point on any shape's outline within max_d of p: { poly, edge, along } (edge k runs
## from vertex k to k+1; along is the distance from vertex k). Empty if none is near.
func nearest_edge(p: Vector2, max_d: float) -> Dictionary:  # (fixed shapes only)
	if not _edges.is_empty() and max_d <= EDGE_CELL * 3.0:
		var near: Array = _near_edge(p, max_d)
		if near.is_empty():
			return {}
		return { "poly": near[0], "edge": near[1], "along": polys[near[0]][near[1]].distance_to(near[2]) }
	var best: Dictionary = {}
	var best_d: float = max_d
	for i: int in polys.size():
		if not boxes[i].grow(max_d).has_point(p):
			continue
		var poly: PackedVector2Array = polys[i]
		for k: int in poly.size():
			var a: Vector2 = poly[k]
			var b: Vector2 = poly[(k + 1) % poly.size()]
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
			var d: float = p.distance_to(q)
			if d < best_d:
				best_d = d
				best = { "poly": i, "edge": k, "along": a.distance_to(q) }
	return best


## The point at `at` and the outward normal there.
func edge_point(at: Dictionary) -> Dictionary:
	var poly: PackedVector2Array = polys[at.poly]
	var a: Vector2 = poly[at.edge]
	var b: Vector2 = poly[(at.edge + 1) % poly.size()]
	var t: Vector2 = (b - a).normalized()
	var p: Vector2 = a + t * at.along
	var n: Vector2 = Vector2(t.y, -t.x)
	if Geometry2D.is_point_in_polygon(p + n * 2.0, poly):
		n = -n
	return { "point": p, "normal": n }


## The outward normal of the outline nearest p (within max_d); `fallback` if none is near.
func normal_at(p: Vector2, max_d: float = 48.0, fallback: Vector2 = Vector2.UP) -> Vector2:
	var at: Dictionary = nearest_edge(p, max_d)
	if at.is_empty():
		return fallback
	return edge_point(at).normal


## Which way round the outline (+1 or -1) heads along `dir` (the facing) from here.
func pick_way(at: Dictionary, dir: float) -> int:
	var poly: PackedVector2Array = polys[at.poly]
	var t: Vector2 = poly[(at.edge + 1) % poly.size()] - poly[at.edge]
	return 1 if t.x * dir >= 0.0 else -1


## Move `at` along its outline by dist, round corners onto the next edges, the way `way` says.
func crawl(at: Dictionary, dist: float, way: int) -> void:
	var poly: PackedVector2Array = polys[at.poly]
	var n: int = poly.size()
	var along: float = at.along + way * dist
	for guard: int in 64:
		var length: float = poly[at.edge].distance_to(poly[(at.edge + 1) % n])
		if along > length:
			along -= length
			at.edge = (at.edge + 1) % n
		elif along < 0.0:
			at.edge = (at.edge - 1 + n) % n
			along += poly[at.edge].distance_to(poly[(at.edge + 1) % n])
		else:
			break
	at.along = along


## Moves a circle out of any shape it overlaps. Returns the pushed position (unchanged if clear).
func push_out(p: Vector2, r: float) -> Vector2:
	if wrap != Vector2.ZERO:  # (worked out on the wrapped point, handed back at the copy asked about)
		var q: Vector2 = Area.wrap_point(p, wrap)
		var w: Vector2 = wrap
		wrap = Vector2.ZERO
		var out: Vector2 = push_out(q, r)
		wrap = w
		return p + (out - q)
	for i: int in polys.size() + live.size():
		var box: Rect2 = boxes[i] if i < polys.size() else live_boxes[i - polys.size()]
		if not box.grow(r).has_point(p):
			continue
		var poly: PackedVector2Array = polys[i] if i < polys.size() else live[i - polys.size()]
		var inside: bool = Geometry2D.is_point_in_polygon(p, poly)
		if not inside and i < polys.size() and not _edges.is_empty() and _near_edge(p, r + 0.01, i).is_empty():
			continue  # clear of this one
		var best: Vector2 = p
		var best_d: float = INF
		for k: int in poly.size():
			var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, poly[k], poly[(k + 1) % poly.size()])
			var d: float = p.distance_to(q)
			if d < best_d:
				best_d = d
				best = q
		if inside:
			p = best + (best - p).normalized() * r
		elif best_d < r:
			p = best + (p - best).normalized() * r
	return p
