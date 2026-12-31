@tool
class_name TerrainFill
extends Node2D
## What a big flat shape is made of, drawn inside it: castle blocks, layered rock, bark, cut glass, or a wet
## shine. Add it as a child of the terrain (an AreaShape or any Polygon2D), above its SceneryEdge.
## Reshape the terrain, then press Redo.

enum Kind { BLOCKS, LAYERS, BARK, GLASS, SHINE }

@export var kind: Kind = Kind.BLOCKS:
	set(v):
		kind = v
		_later()
## How big the blocks, layers or facets are.
@export_range(10, 600, 5, "suffix:px") var size: float = 70.0:
	set(v):
		size = v
		_later()
## How much of it there is.
@export_range(0, 1, 0.05) var amount: float = 0.35:
	set(v):
		amount = v
		_later()
@export var light: Color = Color("#ffffff"):
	set(v):
		light = v
		_later()
@export var dark: Color = Color("#000000"):
	set(v):
		dark = v
		_later()
@export var seed: int = 1:
	set(v):
		seed = v
		_later()
@export_tool_button("Redo", "Reload") var redo_button: Callable = redo

var _mesh: ArrayMesh
var _queued: bool = false


func _ready() -> void:
	redo()


func _later() -> void:
	if _queued or not is_node_ready():
		return
	_queued = true
	redo.call_deferred()


func redo() -> void:
	_queued = false
	_mesh = null
	var p: Polygon2D = get_parent() as Polygon2D
	if p != null and p.polygon.size() > 2:
		var pen: InkPen = InkPen.new()
		pen.rng.seed = seed
		pen.line_w = 3.0
		# (a little in from the edge, off the outline)
		for part: PackedVector2Array in Geometry2D.offset_polygon(p.polygon, -4.0):
			fill(pen, part, p.color)
		if not pen.is_empty():
			_mesh = pen.mesh()
	queue_redraw()


func _draw() -> void:
	if _mesh != null:
		draw_mesh(_mesh, null)


func fill(pen: InkPen, poly: PackedVector2Array, base: Color) -> void:
	var box: Rect2 = InkPen.bounds(poly)
	match kind:
		Kind.BLOCKS:
			var row: int = 0
			var y: float = snappedf(box.position.y, size)
			while y < box.end.y:
				var x: float = snappedf(box.position.x, size * 2.0) - size * (2.0 if row % 2 else 1.0)
				while x < box.end.x:
					if pen.rng.randf() < amount:
						var g: float = size * 0.05
						_part(pen, poly, [Vector2(x + g, y + g), Vector2(x + size * 2.0 - g, y + g), Vector2(x + size * 2.0 - g, y + size - g), Vector2(x + g, y + size - g)],
							base.lerp(light if pen.rng.randf() < 0.6 else dark, pen.rng.randf_range(0.06, 0.2)), 2.5)
					x += size * 2.0
				y += size
				row += 1
		Kind.LAYERS:
			var y: float = box.position.y + size * 0.6
			while y < box.end.y:
				var wave: PackedVector2Array = []
				var low: PackedVector2Array = []
				var x: float = box.position.x - 10.0
				while x < box.end.x + size:
					var up: float = pen.rng.randf_range(-0.12, 0.12) * size
					wave.append(Vector2(x, y + up))
					low.append(Vector2(x, y + up + size * pen.rng.randf_range(0.12, 0.42)))
					x += size * 0.8
				low.reverse()
				var band: PackedVector2Array = wave.duplicate()
				band.append_array(low)
				if pen.rng.randf() < 0.35 + amount:
					_part(pen, poly, band, base.lerp(dark if pen.rng.randf() < 0.7 else light, pen.rng.randf_range(0.1, 0.22)), 0.0)
				_line(pen, poly, wave, 3.0)
				y += size * pen.rng.randf_range(0.8, 1.7)
			_cracks(pen, poly, box, size * 1.6)
		Kind.BARK:
			_cracks(pen, poly, box, size * 0.5)
		Kind.GLASS:
			var pts: PackedVector2Array = poly.duplicate()
			var tries: int = int(box.get_area() / (size * size) * (0.4 + amount))
			for i: int in tries:
				var q: Vector2 = box.position + Vector2(pen.rng.randf(), pen.rng.randf()) * box.size
				if Geometry2D.is_point_in_polygon(q, poly):
					pts.append(q)
			var ids: PackedInt32Array = Geometry2D.triangulate_delaunay(pts)
			for i: int in range(0, ids.size(), 3):
				var a: Vector2 = pts[ids[i]]
				var b: Vector2 = pts[ids[i + 1]]
				var c: Vector2 = pts[ids[i + 2]]
				var mid: Vector2 = (a + b + c) / 3.0
				# paler toward the top left, each side its own
				var k: float = 0.5 * (mid.y - box.position.y) / maxf(1.0, box.size.y) + 0.2 * (mid.x - box.position.x) / maxf(1.0, box.size.x) + pen.rng.randf_range(-0.3, 0.3)
				_part(pen, poly, [a, b, c], base.lerp(light, clampf(0.45 - k, 0.0, 0.75)).lerp(dark, clampf(k - 0.35, 0.0, 0.5)), 2.0)
		Kind.SHINE:
			for part: PackedVector2Array in Geometry2D.offset_polygon(poly, -size * 0.4):
				var run: PackedVector2Array = []
				var n: int = part.size()
				var side: float = 1.0 if SceneryPlan.turn(part) > 0.0 else -1.0
				for i: int in n * 2:  # the edges that face up, in long dashes
					var a: Vector2 = part[i % n]
					var t: Vector2 = (part[(i + 1) % n] - a).normalized()
					var up: bool = (t.orthogonal() * side).dot(Vector2(-0.45, -0.89)) > 0.72
					if up and run.size() < 14 and not (i >= n and run.is_empty()):
						run.append(a)
						continue
					if run.size() > 3:
						pen.line(run, light, size * 0.16, size * 0.05)
						pen.dot(run[-1] + (run[-1] - run[-2]).normalized() * size * 0.4, size * 0.07, light, 10)
					run = []
					if i >= n:
						break


func _cracks(pen: InkPen, poly: PackedVector2Array, box: Rect2, gap: float) -> void:
	var x: float = box.position.x + gap * 0.5
	while x < box.end.x:
		var y: float = box.position.y + pen.rng.randf() * gap * 3.0
		while y < box.end.y:
			var long: float = gap * pen.rng.randf_range(3.0, 9.0)
			if pen.rng.randf() < 0.35 + amount:
				var crack: PackedVector2Array = []
				var drift: float = x
				for i: int in 6:
					crack.append(Vector2(drift, y + long * i / 5.0))
					drift += pen.rng.randf_range(-0.14, 0.14) * gap
				_line(pen, poly, crack, pen.rng.randf_range(2.5, 6.0))
			y += long + gap * pen.rng.randf_range(0.5, 2.5)
		x += gap * pen.rng.randf_range(0.7, 1.4)


func _part(pen: InkPen, poly: PackedVector2Array, piece: PackedVector2Array, c: Color, ink: float) -> void:
	for o: PackedVector2Array in Geometry2D.intersect_polygons(poly, piece):
		pen.fill(o, c)
		if ink > 0.0:
			pen.line(o, dark, ink, -1.0, true)


func _line(pen: InkPen, poly: PackedVector2Array, l: PackedVector2Array, w: float) -> void:
	for o: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(l, poly):
		pen.line(o, dark, w, 1.0)
