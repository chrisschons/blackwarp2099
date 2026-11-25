@tool
class_name EmitShape
extends RefCounted
## Where polygon emitters (EffectLayer.From.POLYGON) put particles: built once from polygons, then
## sampled. Inside: a triangle picked by area, a uniform point in it. Edges: an edge picked by
## length, a point along it, with its outward normal and its direction. A facing filter keeps only
## the edges whose outward normal points within `tolerance` degrees of `facing` (degrees: 0 right,
## 90 down, -90 up), so drips come only off edges facing down.
##   var s: Dictionary = EmitShape.build([poly], 90.0, 30.0)
##   var at: Dictionary = EmitShape.sample(s, true, randf(), randf(), randf())  # { p, n, t }


## The shape of these polygons (all in the same space).
static func build(polys: Array[PackedVector2Array], facing: float = 0.0, tolerance: float = 180.0) -> Dictionary:
	var tris: Array[PackedVector2Array] = []
	var tri_cum: PackedFloat32Array = []
	var edges: Array[Dictionary] = []
	var edge_cum: PackedFloat32Array = []
	var area: float = 0.0
	var length: float = 0.0
	var face: Vector2 = Vector2.from_angle(deg_to_rad(facing))
	var cos_tol: float = cos(deg_to_rad(clampf(tolerance, 0.0, 180.0)))
	for poly: PackedVector2Array in polys:
		if poly.size() < 3:
			continue
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
		for k: int in range(0, idx.size(), 3):
			var t: PackedVector2Array = [poly[idx[k]], poly[idx[k + 1]], poly[idx[k + 2]]]
			var a: float = absf((t[1] - t[0]).cross(t[2] - t[0])) / 2.0
			if a <= 0.0:
				continue
			area += a
			tris.append(t)
			tri_cum.append(area)
		for k: int in poly.size():
			var a: Vector2 = poly[k]
			var b: Vector2 = poly[(k + 1) % poly.size()]
			var len: float = a.distance_to(b)
			if len <= 0.0:
				continue
			var n: Vector2 = outward(poly, a, b)
			if tolerance < 180.0 and n.dot(face) < cos_tol:
				continue
			length += len
			edges.append({ "a": a, "b": b, "n": n })
			edge_cum.append(length)
	return { "tris": tris, "tri_cum": tri_cum, "edges": edges, "edge_cum": edge_cum }


## The outward normal of edge a → b of poly (whichever way round it's wound).
static func outward(poly: PackedVector2Array, a: Vector2, b: Vector2) -> Vector2:
	var t: Vector2 = (b - a).normalized()
	var n: Vector2 = Vector2(t.y, -t.x)
	var mid: Vector2 = (a + b) / 2.0
	var probe: float = maxf(0.01, a.distance_to(b) * 0.001)
	if Geometry2D.is_point_in_polygon(mid + n * probe, poly):
		n = -n
	return n


static func is_empty(shape: Dictionary, on_edge: bool) -> bool:
	return (shape.get("edges" if on_edge else "tris", []) as Array).is_empty()


## A point in the shape (or on its edges) from three randoms in 0–1: { p, n, t } (n and t only on
## an edge). Empty if there's nothing to sample.
static func sample(shape: Dictionary, on_edge: bool, r1: float, r2: float, r3: float) -> Dictionary:
	if is_empty(shape, on_edge):
		return {}
	if on_edge:
		var cum: PackedFloat32Array = shape.edge_cum
		var e: Dictionary = shape.edges[pick(cum, r1 * cum[cum.size() - 1])]
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		return { "p": a.lerp(b, r2), "n": e.n, "t": (b - a).normalized() }
	var cum: PackedFloat32Array = shape.tri_cum
	var t: PackedVector2Array = shape.tris[pick(cum, r1 * cum[cum.size() - 1])]
	var u: float = r2
	var v: float = r3
	if u + v > 1.0:  # (folded back into the triangle: uniform)
		u = 1.0 - u
		v = 1.0 - v
	return { "p": t[0] + (t[1] - t[0]) * u + (t[2] - t[0]) * v }


## The first index whose running total reaches x.
static func pick(cum: PackedFloat32Array, x: float) -> int:
	var i: int = cum.bsearch(x)
	return mini(i, cum.size() - 1)


## Only the parts of a shape within `rect`: edges whose middle is in it, triangles whose centre is.
static func in_rect(shape: Dictionary, rect: Rect2) -> Dictionary:
	var tris: Array[PackedVector2Array] = []
	var tri_cum: PackedFloat32Array = []
	var edges: Array[Dictionary] = []
	var edge_cum: PackedFloat32Array = []
	var area: float = 0.0
	var length: float = 0.0
	for t: PackedVector2Array in shape.get("tris", []):
		if rect.has_point((t[0] + t[1] + t[2]) / 3.0):
			area += absf((t[1] - t[0]).cross(t[2] - t[0])) / 2.0
			tris.append(t)
			tri_cum.append(area)
	for e: Dictionary in shape.get("edges", []):
		var a: Vector2 = e.a
		var b: Vector2 = e.b
		if rect.has_point((a + b) / 2.0):
			length += a.distance_to(b)
			edges.append(e)
			edge_cum.append(length)
	return { "tris": tris, "tri_cum": tri_cum, "edges": edges, "edge_cum": edge_cum }
