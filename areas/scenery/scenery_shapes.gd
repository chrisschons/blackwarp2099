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
		_skull, _spine, _pod, _kelp, _coral, _tubes, _trunk, _slab, _ring, _cable, _mound, _fan, _curtain, _orb,
		_comb, _jelly, _bloom, _feather, _web, _coil, _clam, _tentacle, _flame, _terrace, _bolt, _cactus, _hoodoo, _cocoon][d.shape]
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
	if d.extra == 2:  # bare strings, a drop at the end of each
		for i: int in d.count:
			var s: float = spread(i, d.count)
			var long: float = h * (1.0 if d.count == 1 else pen.rng.randf_range(0.5, 1.0)) - w * 0.1
			var r: float = w * (0.2 if d.count == 1 else 0.36 / d.count + 0.03)
			var turn: float = pen.rng.randf() * TAU
			var string: PackedVector2Array = []
			for j: int in 12:
				var k: float = j / 11.0
				string.append(Vector2(s * w * 0.42 + sin(turn + k * 4.0) * w * 0.07 * k, -long * k))
			pen.line(string, InkPen.INK, r * 1.3 + pen.line_w * 1.6, r * 0.4 + pen.line_w * 1.4)
			pen.shape(blob(pen, string[-1], Vector2(r, r * 1.25), 0.03), d.color)
			pen.line(string, d.color if i % 2 == 0 else d.color_2, r * 1.3, r * 0.4)
			pen.dot(string[-1] + Vector2(-r, -r) * 0.3, r * 0.3, d.color.lightened(0.65))
		return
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
		elif d.extra == 2:  # a chain of little bells
			pen.line(mid, InkPen.INK, pen.line_w * 2.0, 1.0)
			for j: int in range(2, 20, 2):
				var r: float = w * (0.5 / d.count) * lerpf(0.62, 0.3, j / 19.0)
				pen.shape(blob(pen, mid[j], Vector2(r, r * 0.85), 0.05), c if j % 4 else c.lightened(0.3), true, pen.line_w * 0.8)
				pen.dot(mid[j] + Vector2(-r, -r) * 0.3, r * 0.22, c.lightened(0.7))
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
		pen.shape(limb(mid, r * 0.8, r * (1.15 if d.extra == 0 else (0.55 if d.extra == 1 else 0.8))), c)
		var up: float = (mid[-1] - mid[-2]).angle()
		if d.extra == 0:  # open ends
			var rim: PackedVector2Array = []
			for j: int in 12:
				rim.append(mid[-1] + (Vector2.from_angle(TAU * j / 12) * Vector2(r * 0.2, r * 0.58)).rotated(up))
			pen.shape(rim, InkPen.INK, false)
		elif d.extra == 2:  # round ends (fingers)
			pen.shape(blob(pen, mid[-1], Vector2(r, r) * 0.52, 0.04), c.lightened(0.25), false)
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


# ---------------- odd things ----------------

## A clump of six-sided cells. extra 1: some full and glowing, 2: something in a few of them.
static func _comb(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = sqrt(w * h / (d.count * 2.9))
	var cells: PackedVector2Array = []
	var row: int = 0
	var y: float = -r * 0.6
	while y > -h + r * 0.5:
		var n: int = maxi(1, roundi(w / (r * 1.75) * sqrt(maxf(0.1, 1.0 + y / h * 0.85))))
		for i: int in n:
			cells.append(Vector2((i - (n - 1) * 0.5 + (0.25 if row % 2 else -0.25) * float(n > 1)) * r * 1.75, y))
		y -= r * 1.52
		row += 1
	for c: Vector2 in cells:
		pen.shape(_hexagon(c, r * 1.04), d.color, false)
	for i: int in cells.size():
		var c: Vector2 = cells[i]
		var roll: float = pen.rng.randf()
		var full: bool = d.extra > 0 and roll < 0.55
		pen.fill(_hexagon(c, r * 0.74), d.color_2 if full else d.color.darkened(0.55))
		if full:
			pen.fill(_hexagon(c + Vector2(-0.12, -0.14) * r, r * 0.4), d.color_2.lightened(0.4))
		if d.extra == 2 and roll < 0.25:
			pen.shape(blob(pen, c, Vector2(r, r) * 0.52, 0.04), Color("#f4ecd8"), false, pen.line_w * 0.7)
			pen.dot(c + Vector2(r * 0.1, 0), r * 0.2, InkPen.INK)


static func _hexagon(c: Vector2, r: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in 6:
		out.append(c + Vector2.from_angle(TAU * (i + 0.5) / 6) * r)
	return out


## A bell and its arms. Standing, it rests on them; hanging, they trail. extra 1: glowing spots, 2: an eye.
static func _jelly(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var rim: float = -h * (0.34 if d.hangs() else 0.62)
	var top: float = 0.0 if d.hangs() else -h
	var end: float = -h if d.hangs() else 0.0
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var long: float = pen.rng.randf_range(0.6, 1.0) if d.hangs() else 1.0
		var phase: float = pen.rng.randf() * TAU
		var arm: PackedVector2Array = []
		for j: int in 13:
			var k: float = j / 12.0
			arm.append(Vector2(s * w * lerpf(0.36, 0.26, k) + sin(phase + k * 7.0) * w * 0.045, lerpf(rim, end, k * long)))
		pen.line(arm, InkPen.INK, w * 0.05 + pen.line_w * 1.6, pen.line_w * 1.4)
		pen.line(arm, d.color_2 if i % 2 else d.color_2.lightened(0.3), w * 0.05, 1.0)
	var o: PackedVector2Array = []
	for i: int in 15:
		var a: float = PI + PI * i / 14.0
		o.append(Vector2(cos(a) * w * 0.5, rim + sin(a) * (rim - top)))
	for i: int in range(1, 10):  # a frilled rim
		o.append(Vector2(lerpf(0.5, -0.5, i / 10.0) * w, rim + (absf(top - rim) * 0.16 if i % 2 else -absf(top - rim) * 0.05) * signf(end - top)))
	pen.shape(smooth(o), d.color)
	var mid: float = lerpf(rim, top, 0.5)
	pen.fill(leaf(Vector2(-w * 0.3, lerpf(rim, top, 0.45)), -0.9 if end > top else 0.9, w * 0.3, w * 0.07, 0.8 * signf(end - top)), d.color.lightened(0.55))
	if d.extra == 1:
		for i: int in 5:
			pen.dot(Vector2(spread(i, 5) * w * 0.3, lerpf(rim, top, 0.22 + 0.12 * (i % 2))), w * 0.035, d.color_2.lightened(0.45), 10)
	elif d.extra == 2:
		pen.shape(blob(pen, Vector2(w * 0.06, mid), Vector2(w, w) * 0.13, 0.03), Color("#f4ecd8"), false)
		pen.dot(Vector2(w * 0.08, mid), w * 0.06, InkPen.INK, 10)


## A flower on a stem, `count` petals. extra 1: an eye in the middle, 2: teeth, 3: glowing.
static func _bloom(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = w * 0.5
	var stem: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 - d.curl * 0.5, maxf(4.0, h - r), d.curl, 9)
	pen.line(stem, InkPen.INK, pen.line_w * 3.4, pen.line_w * 2.6)
	pen.line(stem, Color("#2b9a6a"), pen.line_w * 1.7)
	if h > w * 1.2:
		for side: float in [-1.0, 1.0]:
			pen.shape(leaf(stem[3 if side > 0.0 else 4], -PI / 2 + side * 1.0, w * 0.4, w * 0.16, side * 0.5, 7), Color("#2b9a6a"), false, pen.line_w * 0.8)
	var c: Vector2 = stem[-1]
	for ring: int in 2:
		for i: int in d.count:
			var a: float = TAU * (i + 0.5 * ring) / d.count + pen.rng.randf_range(-0.08, 0.08)
			pen.shape(leaf(c, a, r * (1.0 if ring == 0 else 0.68), r * minf(1.1, 4.4 / d.count), d.curl * 0.5, 8), d.color if ring == 0 else d.color.lightened(0.3), ring == 0, pen.line_w * 0.8)
	pen.shape(blob(pen, c, Vector2(r, r) * 0.32, 0.05), d.color_2, false)
	match d.extra:
		0:
			for i: int in 7:
				pen.dot(c + Vector2.from_angle(TAU * i / 7) * r * 0.17, r * 0.04, InkPen.INK, 6)
		1:
			pen.shape(blob(pen, c, Vector2(r, r) * 0.24, 0.02), Color("#f4ecd8"), false, pen.line_w * 0.7)
			pen.dot(c + Vector2(r * 0.05, 0), r * 0.12, InkPen.INK, 10)
		2:
			pen.dot(c, r * 0.25, Color("#5a1230"), 14)
			for i: int in 9:
				var u: Vector2 = Vector2.from_angle(TAU * i / 9)
				pen.tri(c + u * r * 0.27 + u.orthogonal() * r * 0.07, c + u * r * 0.27 - u.orthogonal() * r * 0.07, c + u * r * 0.1, Color("#f4ecd8"))
		3:
			pen.dot(c, r * 0.2, d.color_2.lightened(0.5), 12)


## Feathers in a fan. extra 1: an eye spot, 2: bands.
static func _feather(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var order: Array = range(d.count)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(spread(a, d.count)) > absf(spread(b, d.count)))
	for i: int in order:
		var s: float = spread(i, d.count)
		var a: float = -PI / 2 + s * 0.6 + pen.rng.randf_range(-0.06, 0.06)
		var long: float = h * (1.0 - absf(s) * 0.3) * pen.rng.randf_range(0.88, 1.0)
		var bend: float = (s if d.count > 1 else 1.0) * d.curl
		var mid: PackedVector2Array = arc(Vector2(s * w * 0.06, 0), a, long, bend, 17)
		var broad: float = w * (0.8 if d.count == 1 else 1.1 / d.count)
		var vane: Callable = func(k: float) -> float: return broad * 0.5 * (0.08 if k < 0.16 else sin(PI * pow((k - 0.1) / 0.9, 0.75)) * (1.0 if int(k * 16.0) % 5 else 0.74)) if k < 1.0 else 0.0
		pen.shape(around(mid, vane), d.color if i % 2 == 0 or d.extra == 2 else d.color.darkened(0.2))
		if d.extra == 2:
			for j: int in range(5, 15, 3):
				var t: Vector2 = (mid[j + 1] - mid[j - 1]).normalized().orthogonal() * float(vane.call(j / 16.0)) * 0.85
				pen.fill([mid[j] - t, mid[j + 1] - t * 0.9, mid[j + 1] + t * 0.9, mid[j] + t], d.color_2)
		for j: int in range(4, 15):
			for side: float in [-1.0, 1.0]:
				var v: Vector2 = Vector2.from_angle((mid[j + 1] - mid[j]).angle() + side * 0.7) * float(vane.call(j / 16.0)) * 0.85
				pen.line([mid[j], mid[j] + v], InkPen.INK, pen.line_w * 0.45, 0.6)
		pen.line(mid, InkPen.INK, pen.line_w * 1.8, 1.0)
		if d.extra == 1:
			var e: Vector2 = mid[12]
			pen.shape(blob(pen, e, Vector2(broad, broad) * 0.27, 0.03), d.color_2, false, pen.line_w * 0.7)
			pen.dot(e, broad * 0.16, d.color_2.lightened(0.6), 12)
			pen.dot(e, broad * 0.09, InkPen.INK, 10)


## Silk: `count` threads fanning from the root with sagging cross threads. extra 1: dew, 2: its maker.
static func _web(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var ends: PackedVector2Array = []
	for i: int in d.count:
		var s: float = spread(i, d.count)
		ends.append(Vector2(s * w * 0.5, -h * (1.0 - 0.45 * s * s) * pen.rng.randf_range(0.85, 1.0)))
	for ink: bool in [true, false]:
		var c: Color = InkPen.INK if ink else d.color
		var g: float = 1.6 if ink else 0.0
		for e: Vector2 in ends:
			pen.line([Vector2.ZERO, e * 0.5, e], c, 2.2 + g, 1.6 + g)
		for j: int in range(1, 7):
			for i: int in ends.size() - 1:
				var a: Vector2 = ends[i] * j / 6.3
				var b: Vector2 = ends[i + 1] * j / 6.3
				pen.line([a, (a + b) * 0.5 * 0.9, b], c, 1.6 + g)
	if d.extra == 1:
		for i: int in ends.size() - 1:
			for j: int in range(2, 7, 2):
				var p: Vector2 = (ends[i] + ends[i + 1]) * 0.45 * j / 6.3
				pen.dot(p, w * 0.018 + 2.8, InkPen.INK)
				pen.dot(p, w * 0.018 + 1.4, d.color_2)
	elif d.extra == 2:
		var c: Vector2 = Vector2(0, -h * 0.5)
		for i: int in 8:
			var a: float = TAU * (i + 0.5) / 8
			pen.line([c, c + Vector2.from_angle(a) * w * 0.17 + Vector2(0, -w * 0.05), c + Vector2.from_angle(a) * w * 0.26], InkPen.INK, pen.line_w * 1.4, 1.2)
		pen.shape(blob(pen, c, Vector2(w * 0.1, w * 0.12), 0.05), d.color_2)
		for x: float in [-0.03, 0.03]:
			pen.dot(c + Vector2(x * w, -w * 0.05), w * 0.018, Color("#f4ecd8"))


## A spring, `count` turns. extra 1: a bulb at the end.
static func _coil(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var n: int = d.count * 12
	var lean: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 - d.curl * 0.4, h, d.curl, n + 1)
	var thick: float = minf(w * 0.17, h / d.count * 0.4)
	var parts: Array[PackedVector2Array] = [[], []]
	for front: int in 2:
		for turn: int in d.count:
			var p: PackedVector2Array = []
			for j: int in 7:
				var i: int = turn * 12 + j + front * 6
				var k: float = float(i) / n
				p.append(lean[mini(i, n)] + Vector2(cos(TAU * i / 12.0) * w * 0.42 * (1.0 - k * 0.45), sin(TAU * i / 12.0) * thick * 0.5))
			var fat: float = thick * (1.0 - 0.5 * turn / d.count)
			pen.line(p, InkPen.INK, fat + pen.line_w * 2.0)
			pen.line(p, d.color if front else d.color.darkened(0.35), fat)
			if front:
				pen.line([p[1], p[2], p[3]], d.color.lightened(0.5), fat * 0.25)
	if d.extra > 0:
		pen.shape(blob(pen, lean[-1], Vector2(w, w) * 0.2, 0.04), d.color_2)
		pen.dot(lean[-1] + Vector2(-w, -w) * 0.05, w * 0.06, d.color_2.lightened(0.6))


## A big shell, open. extra 1: a pearl, 2: eyes along the lip.
static func _clam(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var c: Vector2 = Vector2(0, -h * 0.42)
	for up: bool in [true, false]:
		var tall: float = h * (0.58 if up else 0.46)
		var o: PackedVector2Array = []
		for i: int in 17:
			var a: float = PI * i / 16.0
			var k: float = 1.0 if i % 4 < 2 else 0.88
			o.append(c + Vector2(cos(a) * w * 0.5, sin(a) * tall * (-1.0 if up else 1.0) * k))
		if up:  # tipped back, the inside showing
			for i: int in o.size():
				o[i] = c + (o[i] - c).rotated(-0.16)
		pen.shape(o, d.color.darkened(0.12) if up else d.color)
		for i: int in range(2, 15, 3):
			pen.line([c.lerp(o[i], 0.35), c.lerp(o[i], 0.92)], InkPen.INK, pen.line_w * 0.8, 1.0)
		if up:
			var lip: PackedVector2Array = []
			for i: int in 13:
				lip.append(c + Vector2(lerpf(-0.47, 0.47, i / 12.0) * w, -h * (0.05 + 0.17 * sin(PI * i / 12.0) + (0.05 if i % 2 else 0.0))))
			for i: int in 13:
				lip.append(c + Vector2(lerpf(0.47, -0.47, i / 12.0) * w, h * (0.02 + (0.09 if i % 2 else 0.03) * sin(PI * i / 12.0))))
			pen.shape(smooth(lip), d.color_2, false)
	if d.extra == 1:
		pen.shape(blob(pen, c + Vector2(w * 0.05, -h * 0.07), Vector2(h, h) * 0.12, 0.02), Color("#fff4fa"), false)
	elif d.extra == 2:
		for i: int in 5:
			pen.dot(c + Vector2(spread(i, 5) * w * 0.32, -h * 0.07), h * 0.055, Color("#f4ecd8"), 10)
			pen.dot(c + Vector2(spread(i, 5) * w * 0.32, -h * 0.07), h * 0.026, InkPen.INK)


## Curling arms with suckers. extra 1: an eye at each tip.
static func _tentacle(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var way: float = 1.0 if (s > 0.0 or (s == 0.0 and d.curl > 0.0)) else -1.0
		var mid: PackedVector2Array = arc(Vector2(s * w * 0.25, 0), -PI / 2 + s * 0.35 - way * 0.25, h * 1.5 * pen.rng.randf_range(0.75, 1.0), way * absf(d.curl) * 11.0, 26)
		var broad: float = w * (0.34 if d.count == 1 else 0.6 / d.count)
		pen.shape(limb(mid, broad, broad * 0.14), d.color if i % 2 == 0 else d.color.darkened(0.15))
		for j: int in range(2, 24, 2):
			var side: Vector2 = (mid[j + 1] - mid[j]).normalized().orthogonal() * -way
			var r: float = broad * lerpf(0.17, 0.04, j / 24.0)
			pen.dot(mid[j] + side * r * 1.4, r + 1.2, InkPen.INK)
			pen.dot(mid[j] + side * r * 1.4, r, d.color_2)
		if d.extra == 1:
			pen.shape(blob(pen, mid[-1], Vector2(w, w) * 0.09, 0.03), Color("#f4ecd8"), false)
			pen.dot(mid[-1], w * 0.04, InkPen.INK)


## Tongues of flame (or anything flame shaped), hotter inside.
static func _flame(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var long: float = h * (1.0 - absf(s) * 0.4) * pen.rng.randf_range(0.8, 1.0)
		var broad: float = w * (0.75 if d.count == 1 else 1.35 / d.count)
		var foot: Vector2 = Vector2(s * w * 0.3, 0)
		var bend: float = pen.rng.randf_range(-1.0, 1.0) * d.curl + s * 0.3
		pen.shape(leaf(foot, -PI / 2, long, broad, bend, 11), d.color, false)
		pen.fill(leaf(foot, -PI / 2, long * 0.7, broad * 0.6, bend, 10), d.color_2)
		pen.fill(leaf(foot, -PI / 2, long * 0.4, broad * 0.32, bend, 8), d.color_2.lightened(0.6))


## Stacked dishes with a wet lip, each spilling into the one below.
static func _terrace(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var step: float = h / d.count
	for i: int in range(d.count - 1, -1, -1):
		var k: float = 1.0 - 0.6 * i / d.count
		var c: Vector2 = Vector2((0.0 if i == 0 else pen.rng.randf_range(-0.09, 0.09)) * w, -step * (i + 1))
		var half: float = w * 0.5 * k
		var o: PackedVector2Array = [c + Vector2(-half, 0)]
		o.append(c + Vector2(half, 0))
		for j: int in range(0, 9):  # drips
			var x: float = lerpf(0.95, -0.95, j / 8.0)
			o.append(c + Vector2(x * half, step * (1.15 if j % 2 else 0.7) * pen.rng.randf_range(0.85, 1.1)))
		pen.shape(o, d.color.lightened(0.45 * i / d.count))
		var pool: PackedVector2Array = []
		for j: int in 16:
			pool.append(c + Vector2(cos(TAU * j / 16) * half, sin(TAU * j / 16) * step * 0.2))
		pen.shape(pool, d.color.lightened(0.5), false)
		var wet: PackedVector2Array = []
		for p: Vector2 in pool:
			wet.append(c + (p - c) * Vector2(0.84, 0.66))
		pen.fill(wet, d.color_2)


## Lightning turned solid: a jagged branching rod. extra 1: beads of light at the ends.
static func _bolt(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var limbs: Array = []
	var trunk: PackedVector2Array = [Vector2.ZERO]
	for i: int in 6:
		trunk.append(Vector2((0.14 if i % 2 else -0.14) * w * pen.rng.randf_range(0.6, 1.3) * (1.0 + d.curl), -h * (i + 1) / 6.0))
	for i: int in d.count:
		var from: Vector2 = trunk[1 + i % 5]
		var side: float = 1.0 if i % 2 else -1.0
		var p: PackedVector2Array = [from]
		for j: int in 3:
			from += Vector2(side * w * 0.14 * pen.rng.randf_range(0.7, 1.2), -h * (0.02 if j % 2 else 0.12))
			p.append(from)
		limbs.append([p, w * 0.07, w * 0.02])
	limbs.append([trunk, w * 0.15, w * 0.03])
	merged(pen, limbs, d.color, false)
	for l: Array in limbs:
		pen.line(l[0], d.color_2, float(l[1]) * 0.35, 1.0)
		if d.extra == 1:
			pen.dot((l[0] as PackedVector2Array)[-1], w * 0.05 + pen.line_w, InkPen.INK, 10)
			pen.dot((l[0] as PackedVector2Array)[-1], w * 0.05, d.color_2.lightened(0.5), 10)


## A ribbed column with arms (`count` limbs in all). extra 1: a flower on top of each.
static func _cactus(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var broad: float = w * (0.62 if d.count == 1 else 0.3)
	var arms: Array[PackedVector2Array] = []
	for i: int in range(1, d.count):
		var side: float = 1.0 if i % 2 else -1.0
		var y: float = -h * pen.rng.randf_range(0.25, 0.5)
		var x: float = side * w * pen.rng.randf_range(0.3, 0.38)
		arms.append(smooth_line([Vector2(0, y), Vector2(x, y - broad * 0.1), Vector2(x * 1.05, y - broad * 0.6), Vector2(x, y - h * pen.rng.randf_range(0.2, 0.38))]))
	arms.append(arc(Vector2.ZERO, -PI / 2 - d.curl * 0.2, h - broad * 0.5, d.curl * 0.4, 9))
	for mid: PackedVector2Array in arms:
		var b: float = broad if mid == arms[-1] else broad * 0.62
		merged(pen, [[mid, b, b * 0.86]], d.color)
		for x: float in [-0.24, 0.0, 0.24]:
			var rib: PackedVector2Array = []
			for j: int in mid.size():
				rib.append(mid[j] + (mid[mini(j + 1, mid.size() - 1)] - mid[maxi(j - 1, 0)]).normalized().orthogonal() * b * x)
			pen.line(rib, d.color_2, pen.line_w * 0.9)
			for j: int in range(1, rib.size(), 2):
				pen.line([rib[j] + Vector2(-b * 0.07, -b * 0.07), rib[j], rib[j] + Vector2(b * 0.07, -b * 0.07)], InkPen.INK, pen.line_w * 0.7)
		if d.extra == 1:
			for i: int in 5:
				pen.shape(leaf(mid[-1] + Vector2(0, -b * 0.3), -PI / 2 + spread(i, 5) * 1.2, b * 0.75, b * 0.3, 0.0, 6), Color("#ff5fa8") if i % 2 else Color("#ffb3d6"), false, pen.line_w * 0.7)


## An open line, rounded off.
static func smooth_line(pts: PackedVector2Array) -> PackedVector2Array:
	for r: int in 2:
		var out: PackedVector2Array = [pts[0]]
		for i: int in pts.size() - 1:
			out.append(pts[i].lerp(pts[i + 1], 0.25))
			out.append(pts[i].lerp(pts[i + 1], 0.75))
		out.append(pts[-1])
		pts = out
	return pts


## A stack of worn layers in two colours, `count` high. extra 1: a wide cap stone balanced on top.
static func _hoodoo(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var y: float = h * 0.03
	var x: float = 0.0
	for i: int in d.count:
		var k: float = float(i) / d.count
		var cap: bool = d.extra > 0 and i == d.count - 1
		var tall: float = (h / d.count) * pen.rng.randf_range(0.85, 1.15)
		var half: float = w * 0.5 * (0.95 if cap else lerpf(1.0, 0.42, k) * pen.rng.randf_range(0.82, 1.05))
		x += pen.rng.randf_range(-0.04, 0.04) * w + d.curl * w * 0.04
		var o: PackedVector2Array = [Vector2(x - half * 0.92, y), Vector2(x - half, y - tall * 0.5), Vector2(x - half * 0.88, y - tall),
			Vector2(x, y - tall * 1.05), Vector2(x + half * 0.88, y - tall), Vector2(x + half, y - tall * 0.45), Vector2(x + half * 0.92, y)]
		var c: Color = [d.color, d.color_2, d.color.lerp(d.color_2, 0.5), d.color.lightened(0.3)][i % 4]
		pen.shape(o, c)
		pen.line([Vector2(x - half * 0.7, y - tall * 0.4), Vector2(x - half * 0.1, y - tall * 0.5), Vector2(x + half * 0.3, y - tall * 0.38)], InkPen.INK, pen.line_w * 0.6, 0.8)
		y -= tall * 0.96


## Something wrapped up. extra 1: an eye looks out, 2: it glows inside.
static func _cocoon(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var k: float = pen.rng.randf_range(0.7, 1.0) if d.count > 1 else 1.0
		var x: float = s * w * 0.32
		var broad: float = w * (0.85 if d.count == 1 else 0.46) * k
		var neck: float = h * 0.28 * k
		for t: float in [-0.12, 0.0, 0.12]:  # what holds it
			pen.line([Vector2(x + t * w, 0), Vector2(x, -neck * 1.2)], InkPen.INK, pen.line_w * 1.1)
		var mid: PackedVector2Array = arc(Vector2(x, -neck * 0.8), -PI / 2, h * k - neck * 0.8, d.curl * 0.4, 13)
		var width: Callable = func(u: float) -> float: return broad * 0.5 * pow(sin(PI * clampf(u, 0.03, 0.97)), 0.7)
		pen.shape(around(mid, width), d.color)
		if d.extra == 2:
			pen.dot(mid[6], broad * 0.28, d.color_2, 14)
			pen.dot(mid[6], broad * 0.15, d.color_2.lightened(0.6), 12)
		for j: int in range(2, 12, 2):  # the wrapping
			var r: float = float(width.call(j / 12.0))
			pen.line([mid[j] + Vector2(-r, -r * 0.18), mid[j] + Vector2(0, r * 0.12), mid[j] + Vector2(r, -r * 0.22)], d.color_2 if d.extra != 2 else d.color.darkened(0.3), pen.line_w * 1.1)
		if d.extra == 1:
			pen.shape(blob(pen, mid[7], Vector2(broad * 0.2, broad * 0.15), 0.04), Color("#ffcf4a"), false)
			pen.dot(mid[7], broad * 0.07, InkPen.INK, 8)
