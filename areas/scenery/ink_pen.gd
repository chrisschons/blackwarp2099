@tool
class_name InkPen
extends RefCounted
## Draws flat shapes with ink lines and halftone shade into one mesh (vertex colours, no texture), so a
## whole placeholder is a single draw. SceneryShapes uses it.

const INK: Color = Color("#0b0a12")

var rng: RandomNumberGenerator = RandomNumberGenerator.new()
## Ink line width (px).
var line_w: float = 3.0
## Everything is mirrored in x = 0 / y = 0 (hanging things are drawn growing up).
var flip: Vector2 = Vector2.ONE
var _v: PackedVector2Array = []
var _c: PackedColorArray = []


func fill(pts: PackedVector2Array, color: Color) -> void:
	if pts.size() < 3:
		return
	var ids: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
	if ids.is_empty():
		pts = Geometry2D.convex_hull(pts)
		ids = Geometry2D.triangulate_polygon(pts)
	for i: int in ids:
		_v.append(pts[i] * flip)
		_c.append(color)


func tri(a: Vector2, b: Vector2, c: Vector2, color: Color) -> void:
	_v.append_array([a * flip, b * flip, c * flip])
	_c.append_array([color, color, color])


func dot(p: Vector2, r: float, color: Color, sides: int = 8) -> void:
	for i: int in sides:
		tri(p, p + Vector2.from_angle(TAU * i / sides) * r, p + Vector2.from_angle(TAU * (i + 1) / sides) * r, color)


## A line whose width goes from w0 to w1, a little uneven like a brush.
func line(pts: PackedVector2Array, color: Color, w0: float, w1: float = -1.0, closed: bool = false) -> void:
	var p: PackedVector2Array = pts.duplicate()
	if closed:
		p.append(pts[0])
	var n: int = p.size()
	if n < 2:
		return
	if w1 < 0.0:
		w1 = w0
	var l: PackedVector2Array = []
	var r: PackedVector2Array = []
	var first: float = 1.0
	for i: int in n:
		var before: Vector2 = p[i - 1] if i > 0 else (p[n - 2] if closed else p[0])
		var after: Vector2 = p[i + 1] if i < n - 1 else (p[1] if closed else p[n - 1])
		var a: Vector2 = (p[i] - before).normalized()
		var b: Vector2 = (after - p[i]).normalized()
		var t: Vector2 = (a + b).normalized()
		if t == Vector2.ZERO:
			t = b if b != Vector2.ZERO else a
		var bite: float = clampf(1.0 / maxf(0.5, absf(t.dot(b if b != Vector2.ZERO else a))), 1.0, 1.6)  # (mitre)
		var u: float = rng.randf_range(0.75, 1.25)
		if i == 0:
			first = u
		elif closed and i == n - 1:
			u = first
		var w: float = lerpf(w0, w1, float(i) / (n - 1)) * 0.5 * u * bite
		l.append(p[i] + t.orthogonal() * w)
		r.append(p[i] - t.orthogonal() * w)
	for i: int in n - 1:
		tri(l[i], r[i], l[i + 1], color)
		tri(r[i], r[i + 1], l[i + 1], color)


## Halftone dots inside `pts`, growing toward `dir` (the shaded side).
func shade(pts: PackedVector2Array, color: Color, dir: Vector2 = Vector2(0.75, 0.65), from: float = 0.45) -> void:
	var box: Rect2 = bounds(pts)
	var cell: float = maxf(5.0, maxf(box.size.x, box.size.y) / 34.0)
	var d: Vector2 = dir.normalized()
	var lo: float = INF
	var hi: float = -INF
	for p: Vector2 in pts:
		lo = minf(lo, p.dot(d))
		hi = maxf(hi, p.dot(d))
	var row: int = 0
	var y: float = snappedf(box.position.y, cell)
	while y < box.end.y:
		var x: float = snappedf(box.position.x, cell * 1.4) + (cell * 0.7 if row % 2 else 0.0)
		while x < box.end.x:
			var p: Vector2 = Vector2(x, y)
			var k: float = (inverse_lerp(lo, hi, p.dot(d)) - from) / (1.0 - from)
			if k > 0.05 and Geometry2D.is_point_in_polygon(p, pts):
				dot(p, cell * 0.52 * sqrt(clampf(k, 0.0, 1.0)), color, 6)
			x += cell * 1.4
		y += cell * 0.7
		row += 1


## A finished shape: colour, halftone shade, ink outline.
func shape(pts: PackedVector2Array, color: Color, shaded: bool = true, w: float = -1.0) -> void:
	fill(pts, color)
	if shaded:
		shade(pts, INK)
	line(pts, INK, line_w if w < 0.0 else w, -1.0, true)


static func bounds(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		r = r.expand(p)
	return r


func is_empty() -> bool:
	return _v.is_empty()


func mesh() -> ArrayMesh:
	var m: ArrayMesh = ArrayMesh.new()
	if _v.is_empty():
		return m
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_COLOR] = _c
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return m
