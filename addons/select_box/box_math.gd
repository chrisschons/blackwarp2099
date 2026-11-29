@tool
extends RefCounted
## The maths behind the select box (addons/select_box/plugin.gd), kept static so it can be tested.
## A box is a Rect2 in "box space"; a handle is (hx, hy), each -1, 0 or 1 (-1 left / top,
## 1 right / bottom, 0 the middle), so (1, 1) is the bottom-right corner and (0, -1) the top edge.

## Smallest scale a drag can reach (keeps transforms invertible).
const MIN_SCALE: float = 0.001


## Where a handle sits on the box.
static func handle_point(r: Rect2, hx: int, hy: int) -> Vector2:
	return r.position + r.size * Vector2((hx + 1) * 0.5, (hy + 1) * 0.5)


## The box's four corners, clockwise from the top left.
static func corners(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end,
		Vector2(r.position.x, r.end.y)])


## The bounds of some points (an empty Rect2 when there are none).
static func points_rect(pts: PackedVector2Array) -> Rect2:
	if pts.is_empty():
		return Rect2()
	var r: Rect2 = Rect2(pts[0], Vector2.ZERO)
	for p: Vector2 in pts:
		r = r.expand(p)
	return r


## A rect through a transform: the bounds of its moved corners.
static func xform_rect(m: Transform2D, r: Rect2) -> Rect2:
	var pts: PackedVector2Array = PackedVector2Array()
	for c: Vector2 in corners(r):
		pts.append(m * c)
	return points_rect(pts)


## The box-space scale for dragging handle (hx, hy) to p. The far side stays put (the middle with
## `from_center`); `keep_aspect` scales both ways alike (an edge drag then scales the other way by
## the same amount, about the middle).
static func scale_box(r: Rect2, hx: int, hy: int, p: Vector2, keep_aspect: bool,
		from_center: bool) -> Transform2D:
	var g: Vector2 = handle_point(r, hx, hy)
	var a: Vector2 = r.get_center() if from_center else handle_point(r, -hx, -hy)
	var s: Vector2 = Vector2.ONE
	if hx != 0 and absf(g.x - a.x) > 1e-6:
		s.x = (p.x - a.x) / (g.x - a.x)
	if hy != 0 and absf(g.y - a.y) > 1e-6:
		s.y = (p.y - a.y) / (g.y - a.y)
	if keep_aspect:
		if hx != 0 and hy != 0:
			var k: float = s.x if absf(s.x) > absf(s.y) else s.y
			s = Vector2(k, k)
		elif hx != 0:
			s.y = absf(s.x)
		elif hy != 0:
			s.x = absf(s.y)
	s.x = _not_zero(s.x)
	s.y = _not_zero(s.y)
	return Transform2D(Vector2(s.x, 0.0), Vector2(0.0, s.y), a - a * s)


## A rotation of `angle` about `pivot`.
static func rotate_about(pivot: Vector2, angle: float) -> Transform2D:
	return Transform2D(0.0, pivot) * Transform2D(angle, Vector2.ZERO) * Transform2D(0.0, -pivot)


## A rotation delta snapped so the result (start + delta) lands on a multiple of `step`.
static func snap_turn(start: float, delta: float, step: float) -> float:
	return snappedf(start + delta, step) - start


## A move locked to its longer axis.
static func axis_lock(d: Vector2) -> Vector2:
	return Vector2(d.x, 0.0) if absf(d.x) >= absf(d.y) else Vector2(0.0, d.y)


## The rotate knob: past the middle of the top edge, `gap` px out, away from the box's middle.
## Returns [top middle, knob] in the frame's output space (screen).
static func knob(frame: Transform2D, r: Rect2, gap: float) -> PackedVector2Array:
	var top: Vector2 = frame * Vector2(r.get_center().x, r.position.y)
	var dir: Vector2 = top - frame * r.get_center()
	dir = dir.normalized() if dir.length() > 0.5 else Vector2.UP
	return PackedVector2Array([top, top + dir * gap])


## How far p is from the segment a–b.
static func segment_distance(p: Vector2, a: Vector2, b: Vector2) -> float:
	return p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b))


static func _not_zero(v: float) -> float:
	if absf(v) >= MIN_SCALE:
		return v
	return MIN_SCALE if v >= 0.0 else -MIN_SCALE


## Which hit a click picks: the smallest, but nothing drawn behind a cover (a Water: its body hides
## what's behind it, so a click anywhere on it gets the water, not the scenery under it). Each hit
## is { area: float (on screen), key: Vector3i (canvas layer, z, tree order: larger is in front),
## cover: bool }. Returns its index, -1 for none.
static func pick(hits: Array) -> int:
	var front: Vector3i = Vector3i(-2147483648, -2147483648, -2147483648)
	for h: Dictionary in hits:
		if h.cover and (h.key as Vector3i) > front:
			front = h.key
	var best: int = -1
	var best_area: float = INF
	for i: int in hits.size():
		var h: Dictionary = hits[i]
		if (h.key as Vector3i) < front:
			continue
		if best == -1 or float(h.area) <= best_area:
			best = i
			best_area = h.area
	return best
