@tool
class_name SceneryShapes
## Placeholder drawings for scenery bits (SceneryBitDef.Shape), till there's a picture. Each is drawn
## growing up from (0, 0) in a box size.x wide and size.y high; hanging ones are mirrored down.


static func build(d: SceneryBitDef, version: int) -> ArrayMesh:
	var pen: InkPen = InkPen.new()
	pen.rng.seed = hash([d.shape, d.size, d.count, version])
	pen.line_w = clampf(maxf(d.size.x, d.size.y) / 45.0, 2.0, 5.0)
	if d.hangs():
		pen.flip = Vector2(1, -1)
	var fn: Callable = [_tuft, _fern, _leaf_big, _bush, _vine, _root, _mushroom, _rock, _crystal, _spike, _bone, _ribs,
		_skull, _spine, _pod, _kelp, _coral, _tubes, _trunk, _slab, _ring, _cable, _mound, _fan, _curtain, _orb][d.shape]
	fn.call(pen, d, d.size.x, d.size.y)
	return pen.mesh()


# ---------------- pieces ----------------

## Points along a bending line: from `p` at angle `a`, `length` long, turning by `bend` radians in all.
static func arc(p: Vector2, a: float, length: float, bend: float, n: int = 9) -> PackedVector2Array:
	var out: PackedVector2Array = [p]
	for i: int in n - 1:
		var k: float = float(i) / (n - 1)
		p += Vector2.from_angle(a + bend * (k * 0.6 + k * k * 0.4)) * length / (n - 1)
		out.append(p)
	return out


## The outline round a line, `width` (0..1 along it) → half width.
static func around(mid: PackedVector2Array, width: Callable) -> PackedVector2Array:
	var l: PackedVector2Array = []
	var r: PackedVector2Array = []
	var n: int = mid.size()
	for i: int in n:
		var t: Vector2 = (mid[mini(i + 1, n - 1)] - mid[maxi(i - 1, 0)]).normalized().orthogonal()
		var w: float = width.call(float(i) / (n - 1))
		l.append(mid[i] + t * w)
		if w > 0.2 or i == 0:
			r.append(mid[i] - t * w)
	r.reverse()
	l.append_array(r)
	return l


static func limb(mid: PackedVector2Array, w0: float, w1: float) -> PackedVector2Array:
	return around(mid, func(k: float) -> float: return lerpf(w0, w1, k) * 0.5)


static func leaf(p: Vector2, a: float, length: float, width: float, bend: float, n: int = 8) -> PackedVector2Array:
	return around(arc(p, a, length, bend, n), func(k: float) -> float: return width * 0.5 * maxf(0.06, sin(PI * pow(k, 0.7))) if k < 1.0 else 0.0)


static func blob(pen: InkPen, c: Vector2, r: Vector2, rough: float = 0.12, n: int = 14) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r * pen.rng.randf_range(1.0 - rough, 1.0 + rough))
	return smooth(out)


## Rounds a closed outline off (Chaikin, once).
static func smooth(pts: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in pts.size():
		var q: Vector2 = pts[(i + 1) % pts.size()]
		out.append(pts[i].lerp(q, 0.25))
		out.append(pts[i].lerp(q, 0.75))
	return out


## Joined limbs with one outline round them all: ink first, then the colour on top.
static func merged(pen: InkPen, limbs: Array, color: Color, shaded: bool = true) -> void:
	for l: Array in limbs:
		pen.fill(limb(l[0], float(l[1]) + pen.line_w * 2.0, float(l[2]) + pen.line_w * 2.0), InkPen.INK)
		pen.dot((l[0] as PackedVector2Array)[-1], float(l[2]) * 0.5 + pen.line_w, InkPen.INK)
	for l: Array in limbs:
		var o: PackedVector2Array = limb(l[0], l[1], l[2])
		pen.fill(o, color)
		pen.dot((l[0] as PackedVector2Array)[-1], float(l[2]) * 0.5, color)
		if shaded and float(l[1]) > 7.0:
			pen.shade(o, InkPen.INK, Vector2(1, 0.25), 0.5)


static func spread(i: int, n: int) -> float:  ## -1..1
	return 0.0 if n <= 1 else 2.0 * i / (n - 1) - 1.0


# ---------------- plants ----------------

static func _tuft(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count) + pen.rng.randf_range(-0.1, 0.1)
		var foot: Vector2 = Vector2(s * w * 0.2, 0)
		var a: float = -PI / 2 + s * 0.45
		var long: float = h * pen.rng.randf_range(0.6, 1.05) * (1.0 - absf(s) * 0.25)
		pen.shape(leaf(foot, a, long, maxf(4.0, w / d.count * 0.75), s * d.curl * 2.6), d.color if i % 2 == 0 else d.color_2, w / d.count > 12.0, pen.line_w * 0.8)
		if d.extra > 0 and i % 2 == 0:  # a bulb at the tip
			var tip: Vector2 = arc(foot, a, long, s * d.curl * 2.6, 8)[-1]
			pen.dot(tip, w * 0.06 + pen.line_w, InkPen.INK, 10)
			pen.dot(tip, w * 0.06, d.color_2.lightened(0.35), 10)


static func _fern(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var order: Array = range(d.count)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(spread(a, d.count)) > absf(spread(b, d.count)))
	for i: int in order:
		var s: float = spread(i, d.count) + pen.rng.randf_range(-0.12, 0.12)
		var mid: PackedVector2Array = arc(Vector2(s * 4.0, 0), -PI / 2 + s * 0.7, Vector2(w * 0.5 * s, h).length() * pen.rng.randf_range(0.8, 1.0), s * (0.6 + d.curl * 1.6), 13)
		var c: Color = d.color if i % 2 == 0 else d.color_2
		var reach: float = minf(w, h) * 0.24
		for j: int in range(2, 12):
			var t: float = (mid[j + 1] - mid[j - 1]).angle()
			var k: float = sin(PI * pow(j / 12.0, 0.8))
			for side: float in [-1.0, 1.0]:
				pen.shape(leaf(mid[j], t + side * 1.05, reach * maxf(0.25, k), reach * 0.36, -side * 0.5, 5), c, false, pen.line_w * 0.6)
		pen.line(mid, InkPen.INK, pen.line_w * 1.6, pen.line_w * 0.5)


static func _leaf_big(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var a: float = -PI / 2 + s * 0.7 + pen.rng.randf_range(-0.12, 0.12)
		var stem: PackedVector2Array = arc(Vector2.ZERO, a, h * 0.42, s * 0.5 + 0.15)
		pen.line(stem, InkPen.INK, pen.line_w * 2.6, pen.line_w * 1.8)
		pen.line(stem, d.color_2, pen.line_w * 1.1)
		var at: Vector2 = stem[-1]
		var turn: float = (stem[-1] - stem[-2]).angle()
		var length: float = h * 0.64 * pen.rng.randf_range(0.85, 1.0)
		var bend: float = (s if s != 0.0 else 0.6) * d.curl * 1.6
		var o: PackedVector2Array = leaf(at, turn, length, w * (0.75 if d.count == 1 else 0.42), bend, 14)
		if d.extra > 0:  # torn edges
			for j: int in range(3, o.size() - 3, 3):
				o[j] = o[j].lerp(at + Vector2.from_angle(turn + bend * 0.4) * length * 0.5, 0.3)
		pen.shape(o, d.color)
		var rib: PackedVector2Array = arc(at, turn, length * 0.92, bend, 9)
		pen.line(rib, InkPen.INK, pen.line_w * 1.2, 1.0)
		for j: int in range(1, 7):
			for side: float in [-1.0, 1.0]:
				var v: Vector2 = Vector2.from_angle((rib[j + 1] - rib[j]).angle() + side * 0.9) * w * 0.13 * sin(PI * j / 8.0)
				pen.line([rib[j], rib[j] + v], InkPen.INK, pen.line_w * 0.7, 0.8)


static func _bush(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var back: bool = i % 2 == 0
		var r: Vector2 = Vector2(w * 0.27, h * (0.42 if back else 0.32)) * pen.rng.randf_range(0.85, 1.1)
		var c: Vector2 = Vector2(s * (w * 0.5 - r.x), -r.y * (1.25 if back else 0.75) * (1.0 - absf(s) * 0.25))
		var o: PackedVector2Array = []
		for j: int in 18:  # scalloped
			o.append(c + Vector2.from_angle(TAU * j / 18) * r * (1.12 if j % 2 else 0.9))
		pen.shape(smooth(o), d.color_2 if back else d.color)
		for j: int in d.extra * 3:
			var p: Vector2 = c + Vector2.from_angle(pen.rng.randf() * TAU) * r * pen.rng.randf_range(0.1, 0.7)
			pen.dot(p, w * 0.035 + 1.5, InkPen.INK)
			pen.dot(p, w * 0.035, d.color.lightened(0.55))


static func _vine(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var mid: PackedVector2Array = []
	var phase: float = pen.rng.randf() * TAU
	for i: int in 15:
		var k: float = i / 14.0
		mid.append(Vector2(sin(phase + k * 5.0) * w * 0.22 * k, -h * k))
	pen.line(mid, InkPen.INK, pen.line_w * 2.6, pen.line_w * 1.6)
	pen.line(mid, d.color_2, pen.line_w * 1.2, pen.line_w * 0.6)
	for i: int in d.count:
		var j: int = clampi(roundi(lerpf(1.0, 13.0, (i + 0.5) / d.count)), 1, 13)
		var side: float = 1.0 if i % 2 else -1.0
		pen.shape(leaf(mid[j], PI / 2 + side * pen.rng.randf_range(0.6, 1.3) if d.hangs() else -PI / 2 + side, w * 0.55, w * 0.32, side * d.curl, 6), d.color, false, pen.line_w * 0.8)
	if d.extra > 0:  # something at the end
		var tip: PackedVector2Array = blob(pen, mid[-1], Vector2(w, w) * 0.24, 0.06)
		pen.shape(tip, d.color.lightened(0.25))
		pen.dot(mid[-1], w * 0.1, InkPen.INK)


static func _root(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var limbs: Array = []
	for i: int in d.count:
		var s: float = spread(i, d.count) + pen.rng.randf_range(-0.15, 0.15)
		var mid: PackedVector2Array = arc(Vector2(s * w * 0.15, 0), -PI / 2 + s * 0.8, h * pen.rng.randf_range(0.6, 1.0), -s * 0.8 * (1.0 + d.curl) + pen.rng.randf_range(-0.5, 0.5), 10)
		for j: int in mid.size():
			mid[j] += Vector2(pen.rng.randf_range(-1, 1), 0) * w * 0.03
		limbs.append([mid, w * 0.16, w * 0.02])
		var side: float = pen.rng.randf_range(-1, 1)
		limbs.append([arc(mid[5], (mid[6] - mid[5]).angle() + signf(side) * 0.7, h * 0.3, -side, 6), w * 0.07, w * 0.015])
	merged(pen, limbs, d.color)


static func _mushroom(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var k: float = 1.0 if d.count == 1 else pen.rng.randf_range(0.5, 1.0)
		var big: float = w * (0.9 if d.count == 1 else 0.5) * k
		var stem: PackedVector2Array = arc(Vector2(s * w * 0.18, 0), -PI / 2 + s * 0.35, h * 0.75 * k, -s * 0.4 + d.curl * pen.rng.randf_range(-1, 1), 8)
		pen.shape(limb(stem, big * 0.24, big * 0.15), d.color_2)
		var top: Vector2 = stem[-1]
		var tall: float = h * k * (0.3 if d.extra != 2 else 0.55)
		var cap: PackedVector2Array = []
		for j: int in 11:
			var a: float = PI + PI * j / 10.0
			cap.append(top + Vector2(cos(a) * big * 0.5, sin(a) * tall * pen.rng.randf_range(0.92, 1.05) + tall * 0.2))
		cap.append(top + Vector2(big * 0.2, tall * 0.02))
		cap.append(top + Vector2(-big * 0.2, tall * 0.02))
		pen.shape(cap, d.color)
		for j: int in 5:
			var x: float = lerpf(-0.36, 0.36, j / 4.0) * big
			pen.line([top + Vector2(x, tall * 0.13), top + Vector2(x * 0.6, 0)], InkPen.INK, 1.5)
		if d.extra == 1:
			for j: int in 4:
				pen.dot(top + Vector2(lerpf(-0.3, 0.3, j / 3.0) * big, -tall * pen.rng.randf_range(0.2, 0.6)), big * 0.045, d.color.lightened(0.6))


static func _pod(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var k: float = pen.rng.randf_range(0.7, 1.0)
		var r: float = w * (0.36 if d.count == 1 else 0.24) * k
		var stem: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 + s * 0.7, maxf(4.0, h * k - r * 2.2), d.curl * (s if s != 0.0 else 1.0) * 1.4, 9)
		pen.line(stem, InkPen.INK, pen.line_w * 3.0, pen.line_w * 2.2)
		pen.line(stem, d.color_2, pen.line_w * 1.4)
		var c: Vector2 = stem[-1] + (stem[-1] - stem[-2]).normalized() * r
		pen.shape(blob(pen, c, Vector2(r, r * 1.15), 0.05), d.color)
		match d.extra:
			1:  # an eye
				pen.shape(blob(pen, c, Vector2(r, r) * 0.6, 0.03), Color("#f4ecd8"), false)
				pen.dot(c + Vector2(r * 0.12, 0), r * 0.3, d.color_2, 12)
				pen.dot(c + Vector2(r * 0.12, 0), r * 0.17, InkPen.INK, 10)
			2:  # a mouth
				pen.shape(leaf(c + Vector2(-r * 0.8, -r * 0.2), 0.0, r * 1.6, r * 0.9, 0.0), Color("#7a1f3d"), false)
				for j: int in 5:
					var x: float = lerpf(-0.5, 0.5, j / 4.0) * r
					pen.tri(c + Vector2(x - r * 0.1, -r * 0.55), c + Vector2(x + r * 0.1, -r * 0.55), c + Vector2(x, -r * 0.1), Color("#f4ecd8"))
			3:  # glowing
				pen.dot(c, r * 0.6, d.color.lightened(0.4), 14)
				pen.dot(c, r * 0.32, d.color.lightened(0.8), 12)


static func _kelp(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var tall: float = h * pen.rng.randf_range(0.6, 1.0)
		var phase: float = pen.rng.randf() * TAU
		var mid: PackedVector2Array = []
		for j: int in 20:
			var k: float = j / 19.0
			mid.append(Vector2(s * w * 0.3 + sin(phase + k * 6.0) * w * 0.12 * k, -tall * k))
		var c: Color = d.color if i % 2 == 0 else d.color_2
		var broad: float = w / d.count * 0.5
		if d.extra == 0:
			pen.shape(around(mid, func(k: float) -> float: return broad * (0.55 + 0.35 * sin(k * 26.0)) * (1.0 - k * k)), c)
			pen.line(mid, InkPen.INK, pen.line_w, 0.5)
		else:  # a stalk with blades and floats
			for j: int in range(2, 19, 2):
				var side: float = 1.0 if j % 4 == 0 else -1.0
				pen.shape(leaf(mid[j], -PI / 2 + side * 0.9, broad * 1.6 + 14.0, broad * 0.5 + 5.0, side * 0.5, 6), c, false, pen.line_w * 0.8)
				pen.dot(mid[j], pen.line_w * 1.9, InkPen.INK)
				pen.dot(mid[j], pen.line_w * 1.1, c.lightened(0.35))
			pen.line(mid, InkPen.INK, pen.line_w * 1.8, 1.0)


static func _coral(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var limbs: Array = []
	_branch(pen, limbs, Vector2.ZERO, -PI / 2, h * 0.38, w * 0.13, 3 if d.count < 4 else 4, d.curl)
	merged(pen, limbs, d.color)
	if d.extra > 0:
		for l: Array in limbs:
			pen.dot((l[0] as PackedVector2Array)[-1], float(l[2]) * 0.42 + 1.0, d.color_2)


static func _branch(pen: InkPen, limbs: Array, p: Vector2, a: float, length: float, width: float, left: int, curl: float) -> void:
	var mid: PackedVector2Array = arc(p, a, length, pen.rng.randf_range(-1, 1) * curl, 6)
	limbs.append([mid, width, width * 0.72])
	if left <= 1:
		return
	var turn: float = (mid[-1] - mid[-2]).angle()
	for s: float in ([-0.5, 0.5] if left % 2 else [-0.7, 0.05, 0.65]):
		_branch(pen, limbs, mid[-1], turn + s + pen.rng.randf_range(-0.15, 0.15), length * pen.rng.randf_range(0.6, 0.8), width * 0.7, left - 1, curl)


static func _tubes(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count) + pen.rng.randf_range(-0.1, 0.1)
		var tall: float = h * pen.rng.randf_range(0.5, 1.0) * (1.0 - absf(s) * 0.2)
		var r: float = w / d.count * 0.62
		var mid: PackedVector2Array = arc(Vector2(s * w * 0.32, 0), -PI / 2 + s * 0.25, tall, s * d.curl, 8)
		var c: Color = d.color if i % 2 == 0 else d.color_2
		pen.shape(limb(mid, r * 0.8, r * (1.15 if d.extra == 0 else 0.55)), c)
		var up: float = (mid[-1] - mid[-2]).angle()
		if d.extra == 0:  # open ends
			var rim: PackedVector2Array = []
			for j: int in 12:
				rim.append(mid[-1] + (Vector2.from_angle(TAU * j / 12) * Vector2(r * 0.2, r * 0.58)).rotated(up))
			pen.shape(rim, InkPen.INK, false)
		else:  # jointed, with whorls (horsetails)
			for j: int in range(1, 8):
				for side: float in [-1.0, 1.0]:
					pen.line(arc(mid[j], up + side * 0.8, r * 1.5 * (1.1 - j / 9.0), -side * 0.6, 4), InkPen.INK, pen.line_w * 1.4, 1.0)
				pen.line([mid[j] + Vector2(-r * 0.4, 0).rotated(up + PI / 2), mid[j] + Vector2(r * 0.4, 0).rotated(up + PI / 2)], InkPen.INK, pen.line_w)


static func _trunk(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var broad: float = w * (0.3 if d.count > 1 else 0.6)
	var mid: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 - d.curl * 0.3, h * (0.72 if d.count > 1 else 1.0), d.curl * 0.6, 12)
	var limbs: Array = [[mid, broad, broad * 0.62]]
	for i: int in d.count if d.count > 1 else 0:
		var s: float = spread(i, d.count)
		limbs.append([arc(mid[-1 - (i % 3)], -PI / 2 + s * 1.2, h * 0.3 * pen.rng.randf_range(0.7, 1.1), -s * 0.9, 7), broad * 0.4, broad * 0.08])
	merged(pen, limbs, d.color)
	if d.extra == 1:  # scale bark
		for j: int in range(1, 11):
			for x: float in [-0.28, 0.0, 0.28]:
				var p: Vector2 = mid[j] + Vector2((x + (0.14 if j % 2 else 0.0)) * broad * 0.8, 0)
				var r: float = broad * 0.09
				pen.fill([p + Vector2(0, -r * 1.6), p + Vector2(r, 0), p + Vector2(0, r * 1.6), p + Vector2(-r, 0)], d.color_2)
	elif d.extra == 2:  # a rounded top and rings (a giant fungus)
		pen.shape(blob(pen, mid[-1], Vector2(broad * 0.36, broad * 0.4), 0.05), d.color)
		for j: int in range(1, 11, 2):
			pen.line([mid[j] + Vector2(-broad * 0.4, 0), mid[j] + Vector2(0, broad * 0.09), mid[j] + Vector2(broad * 0.4, 0)], d.color_2, pen.line_w * 1.8)
	if d.count > 1 and d.extra > 0:
		for i: int in range(1, limbs.size()):
			var tip: Vector2 = (limbs[i][0] as PackedVector2Array)[-1]
			for a: float in [-2.6, -1.9, -1.2, -0.5]:
				pen.shape(leaf(tip, a, w * 0.2, w * 0.05, 0.5 if a > -PI / 2 else -0.5, 5), d.color_2, false, pen.line_w * 0.6)


static func _fan(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var k: float = 1.0 - 0.75 * i / maxf(1.0, d.count)
		var c: Vector2 = Vector2(0, -h * 0.04 * i) if d.extra == 0 else Vector2(0, -h * (0.05 + 0.85 * i / d.count))
		var r: Vector2 = Vector2(w * 0.5, h * 0.95) * k if d.extra == 0 else Vector2(w * 0.5 * (1.0 - 0.12 * i), h * 0.28)
		var o: PackedVector2Array = [c]
		for j: int in 15:
			o.append(c + Vector2.from_angle(PI + PI * j / 14.0) * r * (1.04 if j % 2 else 0.95))
		pen.shape(o, d.color if i % 2 == 0 else d.color_2)
		for j: int in range(2, 13, 2):
			pen.line([c.lerp(o[j + 1], 0.25), c.lerp(o[j + 1], 0.88)], InkPen.INK, pen.line_w * 0.8, 0.8)


static func _curtain(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var long: float = h * pen.rng.randf_range(0.45, 1.0) * (1.0 - absf(s) * 0.3)
		pen.shape(leaf(Vector2(s * w * 0.42, 0), -PI / 2 + pen.rng.randf_range(-0.08, 0.08), long, w / d.count * 1.5, d.curl * pen.rng.randf_range(-0.6, 0.6), 9), d.color if i % 2 else d.color_2, false, pen.line_w * 0.7)
	pen.shape(blob(pen, Vector2.ZERO, Vector2(w * 0.5, h * 0.03 + 4.0), 0.1), d.color, false)


# ---------------- stone, ice, bone ----------------

static func _rock(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var k: float = 1.0 - absf(s) * 0.45
		var half: float = w * (0.5 if d.count == 1 else 0.3) * k
		var x: float = s * (w * 0.5 - half)
		var o: PackedVector2Array = [Vector2(x - half, h * 0.04)]
		var n: int = 6
		for j: int in n:
			var a: float = PI + PI * (j + 0.5) / n
			o.append(Vector2(x + cos(a) * half * pen.rng.randf_range(0.8, 1.0), sin(a) * h * k * pen.rng.randf_range(0.72, 1.0)))
		o.append(Vector2(x + half, h * 0.04))
		pen.fill(o, d.color)
		var mid: Vector2 = Vector2(x + half * 0.15, -h * k * 0.45)
		pen.fill([o[4], o[5], o[6], o[7], Vector2(x + half * 0.2, h * 0.04), mid], d.color_2)
		pen.shade(o, InkPen.INK)
		pen.line([o[4], mid, Vector2(x + half * 0.2, h * 0.02)], InkPen.INK, pen.line_w * 0.8)
		pen.line([mid, o[2]], InkPen.INK, pen.line_w * 0.8, 1.0)
		pen.line(o, InkPen.INK, pen.line_w * 1.2, -1.0, true)
		if d.extra == 3:  # an eye, deep inside
			pen.shape(blob(pen, mid, Vector2(w * 0.16, h * 0.1), 0.04), Color("#ffcf4a"), false)
			pen.fill([mid + Vector2(0, -h * 0.08), mid + Vector2(w * 0.025, 0), mid + Vector2(0, h * 0.08), mid + Vector2(-w * 0.025, 0)], InkPen.INK)
		elif d.extra > 0:  # a cap of snow or moss
			var cap: PackedVector2Array = [o[2], o[3], o[4], o[5]]
			for j: int in [5, 4, 3, 2]:
				cap.append(o[j] + Vector2(pen.rng.randf_range(-2, 2), h * (0.1 + 0.12 * pen.rng.randf())))
			pen.shape(cap, Color("#f2f7ff") if d.extra == 1 else Color("#2fae66"), false)


static func _crystal(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var order: Array = range(d.count)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(spread(a, d.count)) > absf(spread(b, d.count)))
	for i: int in order:
		var s: float = spread(i, d.count)
		var up: Vector2 = Vector2.UP.rotated(s * (0.55 + d.curl * 0.5) + pen.rng.randf_range(-0.08, 0.08))
		var tall: float = h * (1.0 - absf(s) * 0.45) * pen.rng.randf_range(0.85, 1.0)
		var side: Vector2 = -up.orthogonal() * w * (0.17 if d.count > 1 else 0.36) * pen.rng.randf_range(0.8, 1.15)
		var foot: Vector2 = Vector2(s * w * 0.2, 0)
		var neck: Vector2 = foot + up * tall * 0.76
		var tip: Vector2 = foot + up * tall + side * pen.rng.randf_range(-0.3, 0.3)
		var in_l: Vector2 = side * -0.25
		pen.fill([foot - side, neck - side, tip, neck + side, foot + side], d.color)
		pen.fill([foot - side, neck - side, tip, neck + in_l, foot + in_l], d.color_2)
		pen.shade([foot + in_l, neck + in_l, tip, neck + side, foot + side], InkPen.INK, Vector2(0.6, 0.8), 0.4)
		pen.line([foot + in_l, neck + in_l, tip], InkPen.INK, pen.line_w * 0.7)
		pen.line([neck - side, neck + in_l, neck + side], InkPen.INK, pen.line_w * 0.7)
		pen.line([foot - side, neck - side, tip, neck + side, foot + side], InkPen.INK, pen.line_w, -1.0, true)


static func _spike(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var tall: float = h * (1.0 - absf(s) * 0.5) * pen.rng.randf_range(0.7, 1.0)
		var r: float = w * (0.5 if d.count == 1 else 0.7 / d.count)
		var x: float = s * (w * 0.5 - r)
		var mid: PackedVector2Array = []
		for j: int in 9:
			mid.append(Vector2(x + pen.rng.randf_range(-0.06, 0.06) * r * 2.0, -tall * j / 8.0))
		var o: PackedVector2Array = around(mid, func(k: float) -> float: return r * pow(1.0 - k, 0.8) * (1.0 + 0.12 * sin(k * 21.0 + i)))
		pen.shape(o, d.color)
		if d.extra == 0:
			for j: int in range(1, 6):  # drip rings
				var y: float = -tall * j / 7.0
				var rr: float = r * pow(1.0 - j / 7.0, 0.8) * 0.8
				pen.line([Vector2(x - rr, y), Vector2(x - rr * 0.2, y + 3.0), Vector2(x + rr * 0.4, y)], d.color_2, pen.line_w)
		else:  # ice: a shine down one side
			pen.fill([Vector2(x - r * 0.6, -tall * 0.05), Vector2(x - r * 0.25, -tall * 0.05), Vector2(x - r * 0.05, -tall * 0.75)], d.color_2)


static func _bone(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var mid: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 + d.curl * 0.5, h * 0.9, -d.curl * 0.6, 9)
	var broad: float = w * 0.34
	var top: Vector2 = mid[-1]
	var side: Vector2 = (mid[-1] - mid[-2]).normalized().orthogonal() * w * 0.24
	for ink: bool in [true, false]:
		var c: Color = InkPen.INK if ink else d.color
		var g: float = pen.line_w if ink else 0.0
		pen.fill(around(mid, func(k: float) -> float: return broad * (0.36 + 0.5 * pow(absf(k - 0.45) * 1.8, 2.0)) + g), c)
		pen.dot(top + side, w * 0.24 + g, c, 14)
		pen.dot(top - side, w * 0.2 + g, c, 14)
	pen.shade(limb(mid, broad, broad), InkPen.INK, Vector2(1, 0.2), 0.45)
	for j: int in 4 + d.extra * 3:
		var at: Vector2 = mid[pen.rng.randi_range(1, 7)] + Vector2(pen.rng.randf_range(-0.2, 0.2) * broad, 0)
		pen.line([at, at + Vector2(pen.rng.randf_range(-3, 3), -h * 0.06)], InkPen.INK, pen.line_w * 0.9, 0.6)


static func _ribs(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var k: float = 0.0 if d.count == 1 else float(i) / (d.count - 1)
		var x: float = lerpf(-0.45, 0.2, k) * w if d.count > 1 else -w * 0.3 * d.curl
		var tall: float = h * (1.0 - 0.45 * absf(k - 0.4)) * 1.15
		var mid: PackedVector2Array = arc(Vector2(x, 0), -PI / 2 - d.curl * 0.5, tall, d.curl * 2.0, 12)
		var r: float = minf(w / d.count * 0.42, h * 0.09)
		pen.shape(around(mid, func(u: float) -> float: return r * (0.62 - 0.45 * u) if u < 1.0 else 0.0), d.color)
		if d.extra > 0:  # sinew
			pen.line([mid[3], mid[3] + Vector2(w * 0.06, h * 0.05), mid[2]], d.color_2, pen.line_w * 2.0)


static func _spine(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var mid: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 - d.curl * 0.6, h, d.curl * 1.6, d.count + 1)
	for i: int in d.count:
		var a: float = (mid[i + 1] - mid[i]).angle()
		var k: float = 1.0 - 0.55 * i / d.count
		var tall: float = h / d.count
		for side: float in [-1.0, 1.0]:
			pen.shape(leaf(mid[i], a + side * 1.35, w * 0.5 * k, tall * 0.6, -side * 0.6, 6), d.color_2, false)
		var o: PackedVector2Array = []
		for p: Vector2 in [Vector2(-0.42, -0.24), Vector2(0, -0.17), Vector2(0.42, -0.24), Vector2(0.42, 0.24), Vector2(0, 0.17), Vector2(-0.42, 0.24)]:
			o.append(mid[i] + (p * Vector2(tall, w * k)).rotated(a))
		pen.shape(smooth(o), d.color)


static func _skull(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: PackedVector2Array = []
	for p: Vector2 in [Vector2(-0.45, -0.1), Vector2(-0.5, -0.55), Vector2(-0.3, -0.92), Vector2(0.0, -0.95), Vector2(0.14, -0.66), Vector2(0.4, -0.52), Vector2(0.52, -0.3), Vector2(0.46, -0.12), Vector2(0.1, -0.18), Vector2(-0.1, 0.0)]:
		o.append(p * Vector2(w, h) * pen.rng.randf_range(0.95, 1.04))
	pen.shape(smooth(o), d.color)
	pen.shape(blob(pen, Vector2(-0.16 * w, -0.58 * h), Vector2(w * 0.12, h * 0.17), 0.1), InkPen.INK, false)
	pen.dot(Vector2(0.36 * w, -0.4 * h), w * 0.03, InkPen.INK)
	for i: int in 6:
		var x: float = lerpf(0.08, 0.46, i / 5.0) * w
		pen.fill([Vector2(x - w * 0.025, -h * 0.16), Vector2(x + w * 0.025, -h * 0.16), Vector2(x, h * 0.02)], d.color_2)
	if d.extra > 0:  # horns
		for s: float in [0.0, 1.0]:
			pen.shape(leaf(Vector2(-0.3 + s * 0.12, -0.85) * Vector2(w, h), -PI / 2 - 0.7, h * 0.75, w * 0.12, 1.4, 8), d.color_2)


static func _mound(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: PackedVector2Array = []
	for i: int in 13:
		var k: float = i / 12.0
		o.append(Vector2(lerpf(-0.5, 0.5, k) * w, -h * pow(sin(PI * k), 0.7) * pen.rng.randf_range(0.88, 1.05)))
	for i: int in range(11, 0, -1):  # a dripping lower edge
		o.append(Vector2(lerpf(-0.5, 0.5, i / 12.0) * w, h * (0.12 if i % 2 else 0.42) * pen.rng.randf_range(0.7, 1.2)))
	o = smooth(o)
	pen.shape(o, d.color)
	for i: int in d.count:
		var p: Vector2 = Vector2(pen.rng.randf_range(-0.32, 0.32) * w, -h * pen.rng.randf_range(0.1, 0.6))
		pen.dot(p, maxf(1.6, h * 0.05), d.color_2)


# ---------------- made things ----------------

static func _slab(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var half: float = w * (0.46 if d.count == 1 else 0.3)
		var x: float = s * (w * 0.5 - half)
		var tall: float = h * (1.0 if d.count == 1 else pen.rng.randf_range(0.45, 1.0))
		var slant: float = d.curl * tall * 0.2
		var o: PackedVector2Array = [Vector2(x - half, h * 0.04), Vector2(x - half * 0.86 + slant, -tall * pen.rng.randf_range(0.8, 1.0)),
			Vector2(x - half * 0.2 + slant, -tall), Vector2(x + half * 0.1 + slant, -tall * 0.86), Vector2(x + half * 0.84 + slant, -tall * pen.rng.randf_range(0.7, 0.96)), Vector2(x + half, h * 0.04)]
		pen.shape(o, d.color)
		for j: int in d.extra * 2:  # glyphs
			var c: Vector2 = Vector2(x + slant * (0.2 + 0.25 * j) - half * 0.1, -tall * (0.2 + 0.6 * j / maxf(1.0, d.extra * 2.0)))
			var r: float = minf(half * 0.42, tall * 0.1)
			match pen.rng.randi() % 4:
				0:
					pen.line(blob(pen, c, Vector2(r, r), 0.0, 6), d.color_2, pen.line_w * 1.3, -1.0, true)
					pen.dot(c, r * 0.3, d.color_2)
				1:
					pen.line([c + Vector2(-r, r), c + Vector2(0, -r), c + Vector2(r, r)], d.color_2, pen.line_w * 1.3)
				2:
					for y: float in [-0.8, 0.0, 0.8]:
						pen.line([c + Vector2(-r, y * r), c + Vector2(r * (0.3 + absf(y)), y * r)], d.color_2, pen.line_w * 1.3)
				3:
					pen.line([c + Vector2(-r, 0), c + Vector2(r, 0)], d.color_2, pen.line_w * 1.3)
					pen.line([c + Vector2(0, -r), c + Vector2(0, r), c + Vector2(r, r)], d.color_2, pen.line_w * 1.3)


static func _ring(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var c: Vector2 = Vector2(0, -h + w * 0.5)
	var o: PackedVector2Array = []
	var inner: PackedVector2Array = []
	var from: float = PI - 0.75
	var to: float = TAU + (0.75 if d.count > 1 else -0.5)  # (count 1: broken off)
	for i: int in 25:
		var a: float = lerpf(from, to, i / 24.0)
		o.append(c + Vector2.from_angle(a) * w * 0.5)
		inner.append(c + Vector2.from_angle(a) * w * 0.36)
	inner.reverse()
	o.append_array(inner)
	pen.shape(o, d.color)
	for i: int in 9:
		var a: float = lerpf(from + 0.2, to - 0.2, i / 8.0)
		pen.line([c + Vector2.from_angle(a) * w * 0.4, c + Vector2.from_angle(a) * w * 0.46], d.color_2 if i % 2 == 0 else InkPen.INK, w * 0.035)


static func _cable(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var mid: PackedVector2Array = arc(Vector2(s * w * 0.3, 0), -PI / 2 + s * 0.2, h * pen.rng.randf_range(0.5, 0.95), d.curl * pen.rng.randf_range(-1.4, 1.4), 12)
		var r: float = maxf(5.0, w * 0.1)
		pen.line(mid, InkPen.INK, r + pen.line_w * 2.0)
		pen.line(mid, d.color if i % 2 == 0 else d.color.darkened(0.3), r)
		for j: int in range(1, 11, 2):
			var t: Vector2 = (mid[j + 1] - mid[j]).normalized().orthogonal() * r * 0.6
			pen.line([mid[j] - t, mid[j] + t], InkPen.INK, pen.line_w * 0.9)
		pen.shape(blob(pen, mid[-1], Vector2(r, r * 1.3), 0.04), d.color_2, false)


static func _orb(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = minf(w * 0.5, h * 0.62)
	var c: Vector2 = Vector2(0, -h + r)
	pen.shape(blob(pen, c, Vector2(r, r), 0.03 if d.extra != 2 else 0.12), d.color)
	match d.extra:
		0:
			pass
		1:  # a machine eye
			pen.line(blob(pen, c, Vector2(r, r) * 0.7, 0.0), InkPen.INK, pen.line_w, -1.0, true)
			pen.shape(blob(pen, c, Vector2(r, r) * 0.45, 0.02), d.color_2)
			pen.dot(c, r * 0.18, d.color_2.lightened(0.7), 12)
		2:  # broken open, crystals inside
			pen.shape(blob(pen, c + Vector2(r * 0.1, r * 0.05), Vector2(r, r) * 0.66, 0.1), InkPen.INK, false)
			for i: int in 9:
				var a: float = TAU * i / 9.0
				var foot: Vector2 = c + Vector2(r * 0.1, r * 0.05) + Vector2.from_angle(a) * r * 0.6
				var side: Vector2 = Vector2.from_angle(a + PI / 2) * r * 0.15
				pen.tri(foot - side, foot + side, foot - Vector2.from_angle(a) * r * pen.rng.randf_range(0.3, 0.5), d.color_2 if i % 2 else d.color_2.lightened(0.4))
	for i: int in d.count if d.extra == 3 else 0:  # spines (urchins)
		var a: float = PI + PI * (i + 0.5) / d.count
		pen.line([c + Vector2.from_angle(a) * r * 0.8, c + Vector2.from_angle(a) * r * 1.9], InkPen.INK, pen.line_w * 2.2, 1.0)
