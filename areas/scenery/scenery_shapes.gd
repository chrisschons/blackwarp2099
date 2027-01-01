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
		_comb, _jelly, _bloom, _feather, _web, _coil, _clam, _tentacle, _flame, _terrace, _bolt, _cactus, _hoodoo, _cocoon,
		_panel, _gear, _piston, _pipe, _cube, _solid, _jar, _window, _lamp, _circuit, _console, _biopipe, _mask, _egg, _turbine, _chain, _girder,
		_pillar, _candles, _gargoyle, _chandelier, _banner, _coffin, _armour, _tower, _clock, _goop, _bubbles, _bracket, _ferro, _pine, _stream, _palm, _shell, _boat,
		_salt, _plates][d.shape]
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


# ---------------- inside ships ----------------

static func box(x0: float, y0: float, x1: float, y1: float, cut: float = 0.0) -> PackedVector2Array:
	if cut <= 0.0:
		return [Vector2(x0, y1), Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1)]
	return [Vector2(x0, y1), Vector2(x0, y0 + cut), Vector2(x0 + cut, y0), Vector2(x1 - cut, y0), Vector2(x1, y0 + cut), Vector2(x1, y1)]


static func disc(c: Vector2, r: float, n: int = 20) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in n:
		out.append(c + Vector2.from_angle(TAU * i / n) * r)
	return out


## A wall panel with `count` lights. extra 1: vent slats, 2: warning stripes, 3: a round hatch.
static func _panel(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var half: float = w * 0.5
	var cut: float = minf(w, h) * 0.18
	pen.shape(box(-half, -h, half, 0.0, cut), d.color)
	var m: float = minf(w, h) * 0.12
	pen.line(box(-half + m, -h + m, half - m, -m, cut * 0.7), InkPen.INK, pen.line_w * 0.7, -1.0, true)
	match d.extra:
		0, 1:
			for i: int in 5 if d.extra == 1 else 0:
				var y: float = lerpf(-h * 0.72, -h * 0.25, i / 4.0)
				pen.line([Vector2(-half * 0.6, y), Vector2(half * 0.6, y)], InkPen.INK, h * 0.05)
		2:
			for i: int in 5:
				var x: float = lerpf(-half * 0.72, half * 0.42, i / 4.0)
				pen.fill([Vector2(x, -h * 0.2), Vector2(x + w * 0.09, -h * 0.55), Vector2(x + w * 0.17, -h * 0.55), Vector2(x + w * 0.08, -h * 0.2)], d.color_2)
		3:
			var r: float = minf(w, h) * 0.3
			pen.shape(disc(Vector2(0, -h * 0.5), r), d.color.darkened(0.3))
			pen.line(disc(Vector2(0, -h * 0.5), r * 0.66), d.color_2, pen.line_w * 1.6, -1.0, true)
			pen.line([Vector2(-r * 0.5, -h * 0.5), Vector2(r * 0.5, -h * 0.5)], InkPen.INK, pen.line_w * 2.0)
	for i: int in d.count:
		var p: Vector2 = Vector2(spread(i, d.count) * half * 0.6, -h + m * 1.7)
		pen.dot(p, m * 0.34 + 1.5, InkPen.INK)
		pen.dot(p, m * 0.34, d.color_2 if i % 3 else d.color_2.lightened(0.5))


## A cogwheel with `count` teeth, on a post when it's taller than wide. extra 1: spokes.
static func _gear(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = w * 0.5
	var c: Vector2 = Vector2(0, -h + r)
	if h > w * 1.1:
		pen.shape(box(-w * 0.09, c.y, w * 0.09, 0.0), d.color_2.darkened(0.3))
	var o: PackedVector2Array = []
	for i: int in d.count:
		for k: Vector2 in [Vector2(0.0, 0.8), Vector2(0.18, 1.0), Vector2(0.5, 1.0), Vector2(0.68, 0.8)]:
			o.append(c + Vector2.from_angle(TAU * (i + k.x) / d.count) * r * k.y)
	pen.shape(o, d.color)
	if d.extra == 1:
		for i: int in 5:
			var a: float = TAU * i / 5.0
			pen.shape([c + Vector2.from_angle(a + 0.2) * r * 0.32, c + Vector2.from_angle(a + 0.16) * r * 0.64, c + Vector2.from_angle(a + 0.62) * r * 0.68, c + Vector2.from_angle(a + 1.1) * r * 0.64, c + Vector2.from_angle(a + 1.06) * r * 0.32], d.color.darkened(0.7), false, pen.line_w * 0.7)
	else:
		pen.line(disc(c, r * 0.62), InkPen.INK, pen.line_w * 0.8, -1.0, true)
	pen.shape(disc(c, r * 0.24, 14), d.color_2, false)
	pen.dot(c, r * 0.09, InkPen.INK)


## Cylinders with rods pushed out to different lengths. extra 1: steam caps.
static func _piston(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var x: float = spread(i, d.count) * w * 0.34
		var half: float = w * (0.34 if d.count == 1 else 0.42 / d.count)
		var out: float = pen.rng.randf_range(0.7, 1.0) * h
		pen.shape(box(x - half * 0.36, -out, x + half * 0.36, -h * 0.4), Color("#e4e8ee"))
		pen.shape(box(x - half * 0.95, -out, x + half * 0.95, -out + h * 0.12, half * 0.3), d.color_2)
		pen.shape(box(x - half, -h * 0.52, x + half, 0.0, half * 0.25), d.color)
		for y: float in [0.42, 0.14]:
			pen.fill(box(x - half * 0.96, -h * y, x + half * 0.96, -h * (y - 0.05)), d.color_2)
		if d.extra == 1:
			pen.shape(disc(Vector2(x, -h * 0.28), half * 0.4, 12), Color("#f4ecd8"), false)
			pen.line([Vector2(x, -h * 0.28), Vector2(x + half * 0.2, -h * 0.28 - half * 0.25)], Color("#e8304a"), pen.line_w)


## Pipes that turn square corners, with collars. extra 1: a valve wheel, 2: a leak.
static func _pipe(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var limbs: Array = []
	var fat: float = w * (0.26 if d.count == 1 else 0.6 / d.count)
	for i: int in d.count:
		var x: float = spread(i, d.count) * w * 0.32
		var way: float = 1.0 if (x > 0.0 or (d.count == 1 and d.curl >= 0.0)) else -1.0
		var tall: float = h * (1.0 - 0.28 * (i % 3)) - fat * 0.5
		var line: PackedVector2Array = [Vector2(x, 0), Vector2(x, -tall + fat * 0.7), Vector2(x + way * fat * 0.2, -tall + fat * 0.2), Vector2(x + way * fat * 0.7, -tall), Vector2(x + way * w * 0.3, -tall)]
		limbs.append([line, fat, fat])
	for i: int in limbs.size():
		merged(pen, [limbs[i]], d.color if i % 2 == 0 else d.color.lerp(d.color_2, 0.55))
		var l: PackedVector2Array = limbs[i][0]
		for y: float in [0.12, 0.72]:
			var p: Vector2 = l[0].lerp(l[1], y)
			pen.shape(box(p.x - fat * 0.68, p.y - fat * 0.16, p.x + fat * 0.68, p.y + fat * 0.16), d.color_2, false, pen.line_w * 0.8)
		var e: Vector2 = l[-1]
		pen.shape(box(e.x - fat * 0.14, e.y - fat * 0.68, e.x + fat * 0.14, e.y + fat * 0.68), d.color_2, false, pen.line_w * 0.8)
	if d.extra == 1:
		var c: Vector2 = Vector2(spread(0, d.count) * w * 0.32, -h * 0.42)
		for k: int in 2:
			pen.line(disc(c, fat * 0.9), InkPen.INK if k == 0 else Color("#ff4a3c"), fat * (0.42 if k == 0 else 0.2), -1.0, true)
		for k: int in 3:
			var u: Vector2 = Vector2.from_angle(TAU * k / 6.0 + 0.3) * fat * 0.8
			pen.line([c - u, c + u], InkPen.INK, pen.line_w * 1.4)
	elif d.extra == 2:
		var e: Vector2 = (limbs[0][0] as PackedVector2Array)[-1]
		pen.shape(leaf(e, -PI / 2 if d.hangs() else PI / 2, h * 0.4, fat * 0.6, 0.0), Color("#8af03c"), false, pen.line_w * 0.8)


## Cubes seen from a corner, stacked. extra 1: glowing edges, 2: one has an eye.
static func _cube(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var rows: int = 1
	while rows * (rows + 1) / 2 < d.count:
		rows += 1
	var r: float = minf(w / (rows * 1.74), h / (rows * 1.5 + 0.5))
	var left: int = d.count
	for row: int in rows:
		var n: int = mini(rows - row, left)
		for i: int in n:
			var c: Vector2 = Vector2((i - (n - 1) * 0.5) * r * 1.74, -r - row * r * 1.5)
			var q: PackedVector2Array = []
			for k: int in 6:
				q.append(c + Vector2.from_angle(TAU * k / 6.0 - PI / 2) * r)
			pen.fill([c, q[5], q[0], q[1]], d.color.lightened(0.45))
			pen.fill([c, q[1], q[2], q[3]], d.color.darkened(0.45))
			pen.fill([c, q[3], q[4], q[5]], d.color)
			pen.shade([c, q[3], q[4], q[5]], InkPen.INK, Vector2(0.4, 1), 0.4)
			for k: int in [1, 3, 5]:
				pen.line([c, q[k]], d.color_2 if d.extra == 1 else InkPen.INK, pen.line_w * (1.5 if d.extra == 1 else 0.9))
			pen.line(q, InkPen.INK, pen.line_w * 1.1, -1.0, true)
			if d.extra == 2 and row == rows - 1:
				pen.shape(blob(pen, c + Vector2(-r * 0.43, r * 0.25), Vector2(r * 0.28, r * 0.2), 0.02), Color("#f4ecd8"), false)
				pen.dot(c + Vector2(-r * 0.4, r * 0.25), r * 0.11, d.color_2)
		left -= n


## A perfect solid hanging over a beam of light. extra 0: a cut gem, 1: a ringed ball, 2: a pyramid with an eye, 3: a star.
static func _solid(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = minf(w * 0.5, h * 0.38)
	var c: Vector2 = Vector2(0, -h + r)
	pen.shape(box(-w * 0.2, -h * 0.07, w * 0.2, 0.0, h * 0.03), d.color.darkened(0.4), false)
	for i: int in 5:  # the beam, in dashes
		var y: float = lerpf(-h * 0.1, c.y + r * 1.15, i / 5.0)
		if y > c.y + r:
			pen.line([Vector2(-w * 0.13 * (1.0 - i * 0.14), y), Vector2(w * 0.13 * (1.0 - i * 0.14), y)], d.color_2, pen.line_w * 1.2)
	match d.extra:
		0:
			var q: PackedVector2Array = [c + Vector2(0, -r), c + Vector2(r * 0.72, 0), c + Vector2(0, r), c + Vector2(-r * 0.72, 0)]
			pen.fill(q, d.color)
			pen.fill([q[0], c + Vector2(-r * 0.2, r * 0.14), q[3]], d.color.lightened(0.45))
			pen.fill([q[2], q[1], c + Vector2(-r * 0.2, r * 0.14)], d.color.darkened(0.4))
			pen.line([q[3], c + Vector2(-r * 0.2, r * 0.14), q[1]], InkPen.INK, pen.line_w * 0.8)
			pen.line([q[0], c + Vector2(-r * 0.2, r * 0.14), q[2]], InkPen.INK, pen.line_w * 0.8)
			pen.line(q, InkPen.INK, pen.line_w * 1.2, -1.0, true)
		1:
			var ring: PackedVector2Array = []
			for i: int in 25:
				ring.append(c + (Vector2.from_angle(PI + TAU * i / 24.0) * Vector2(r * 1.05, r * 0.3)).rotated(-0.3))
			pen.line(ring.slice(0, 13), InkPen.INK, pen.line_w * 4.0)
			pen.line(ring.slice(0, 13), d.color_2, pen.line_w * 2.0)
			pen.shape(disc(c, r * 0.68, 24), d.color)
			pen.line(ring.slice(12, 25), InkPen.INK, pen.line_w * 4.0)
			pen.line(ring.slice(12, 25), d.color_2, pen.line_w * 2.0)
		2:
			pen.fill([c + Vector2(0, -r), c + Vector2(r * 0.95, r * 0.7), c + Vector2(-r * 0.95, r * 0.7)], d.color)
			pen.fill([c + Vector2(0, -r), c + Vector2(r * 0.95, r * 0.7), c + Vector2(r * 0.35, r * 0.95)], d.color.darkened(0.4))
			pen.fill([c + Vector2(-r * 0.95, r * 0.7), c + Vector2(r * 0.35, r * 0.95), c + Vector2(r * 0.35, r * 0.6)], d.color)
			pen.line([c + Vector2(0, -r), c + Vector2(r * 0.95, r * 0.7), c + Vector2(r * 0.35, r * 0.95), c + Vector2(-r * 0.95, r * 0.7)], InkPen.INK, pen.line_w * 1.2, -1.0, true)
			pen.line([c + Vector2(0, -r), c + Vector2(r * 0.35, r * 0.95)], InkPen.INK, pen.line_w)
			pen.shape(blob(pen, c + Vector2(-r * 0.12, r * 0.25), Vector2(r * 0.26, r * 0.17), 0.02), Color("#f4ecd8"), false)
			pen.dot(c + Vector2(-r * 0.1, r * 0.25), r * 0.1, d.color_2)
		3:
			var o: PackedVector2Array = []
			for i: int in 16:
				o.append(c + Vector2.from_angle(TAU * i / 16 - PI / 2) * r * (1.0 if i % 4 == 0 else (0.72 if i % 2 == 0 else 0.36)))
			pen.shape(o, d.color)
			for i: int in 8:
				pen.line([c, o[i * 2]], InkPen.INK, pen.line_w * 0.7)
			pen.dot(c, r * 0.2, d.color_2, 12)


## Glass with something in it. extra 0: a brain, 1: an eye, 2: a curled thing, 3: a plant.
static func _jar(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var x: float = spread(i, d.count) * w * 0.34
		var half: float = w * (0.44 if d.count == 1 else 0.42 / d.count)
		var tall: float = h * (1.0 if d.count == 1 else pen.rng.randf_range(0.65, 1.0))
		var base: float = tall * 0.14
		var glass: PackedVector2Array = [Vector2(x - half * 0.86, -base)]
		for j: int in 9:
			glass.append(Vector2(x, -tall + half * 0.7) + Vector2.from_angle(PI + PI * j / 8.0) * Vector2(half * 0.86, half * 0.7))
		glass.append(Vector2(x + half * 0.86, -base))
		pen.shape(glass, d.color, false)
		var c: Vector2 = Vector2(x, -base - (tall - base) * 0.47)
		var r: float = minf(half * 0.56, tall * 0.26)
		match (d.extra + (i if d.count > 1 else 0)) % 4:
			0:
				pen.shape(blob(pen, c, Vector2(r, r * 0.8), 0.14), d.color_2)
				pen.line([c + Vector2(0, -r * 0.7), c + Vector2(r * 0.1, -r * 0.2), c + Vector2(-r * 0.1, r * 0.2), c + Vector2(0, r * 0.7)], InkPen.INK, pen.line_w)
				pen.line([c + Vector2(0, r * 0.8), c + Vector2(r * 0.2, r * 1.4)], d.color_2, pen.line_w * 1.6, 1.0)
			1:
				pen.shape(disc(c, r * 0.9), Color("#f4ecd8"))
				pen.dot(c + Vector2(r * 0.15, 0), r * 0.46, d.color_2, 14)
				pen.dot(c + Vector2(r * 0.15, 0), r * 0.24, InkPen.INK, 12)
			2:
				pen.shape(limb(arc(c + Vector2(-r * 0.7, r * 1.1), -PI / 2, r * 4.4, 5.6, 20), r * 0.62, r * 0.1), d.color_2)
				pen.shape(disc(c + Vector2(-r * 0.6, r * 0.9), r * 0.42, 12), d.color_2)
				pen.dot(c + Vector2(-r * 0.7, r * 0.85), r * 0.12, InkPen.INK)
			3:
				for s: float in [-1.0, 0.0, 1.0]:
					pen.shape(leaf(Vector2(x, -base), -PI / 2 + s * 0.45, tall * (0.62 if s == 0.0 else 0.48), half * 0.42, s * 0.6), d.color_2, false, pen.line_w * 0.8)
		pen.line([Vector2(x - half * 0.62, -base - tall * 0.08), Vector2(x - half * 0.62, -tall + half * 0.75), Vector2(x - half * 0.4, -tall + half * 0.36)], Color.WHITE, pen.line_w * 1.6)
		for j: int in 4:
			pen.dot(Vector2(x + half * pen.rng.randf_range(0.2, 0.6), -pen.rng.randf_range(0.25, 0.85) * tall), half * 0.06, Color.WHITE, 6)
		pen.shape(box(x - half, -base, x + half, 0.0, base * 0.3), d.color.darkened(0.55))
		pen.dot(Vector2(x, -base * 0.5), base * 0.16, d.color_2)


## A pointed window of coloured glass, `count` rows. extra 1: an eye at the top.
static func _window(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var frame: Callable = func(k: float) -> PackedVector2Array:
		var half: float = w * 0.5 * k
		var top: float = -h * (0.5 + 0.5 * k)
		var o: PackedVector2Array = [Vector2(-half, -h * (1.0 - k) * 0.5), Vector2(-half, -h * 0.58)]
		for i: int in range(1, 6):
			o.append(Vector2(lerpf(-half, 0.0, 1.0 - cos(i / 6.0 * PI / 2)), lerpf(-h * 0.58, top, sin(i / 6.0 * PI / 2))))
		o.append(Vector2(0, top))
		for i: int in range(5, 0, -1):
			o.append(Vector2(-o[i + 1].x, o[i + 1].y))
		o.append_array(PackedVector2Array([Vector2(half, -h * 0.58), Vector2(half, -h * (1.0 - k) * 0.5)]))
		return o
	pen.shape(frame.call(1.0), d.color)
	var glass: PackedVector2Array = frame.call(0.82)
	for row: int in d.count:
		for x: int in 3:
			var a: Vector2 = Vector2(lerpf(-0.41, 0.41, x / 3.0) * w, lerpf(-h * 0.09, -h * 0.92, float(row) / d.count))
			var b: Vector2 = Vector2(lerpf(-0.41, 0.41, (x + 1) / 3.0) * w, lerpf(-h * 0.09, -h * 0.92, float(row + 1) / d.count))
			var c: Color = Color.from_hsv(fposmod(d.color_2.h + 0.17 * ((row * 2 + x + pen.rng.randi() % 2) % 5), 1.0), d.color_2.s, d.color_2.v)
			for part: PackedVector2Array in Geometry2D.intersect_polygons(glass, [a, Vector2(b.x, a.y), b, Vector2(a.x, b.y)]):
				pen.shape(part, c, false, pen.line_w * 0.9)
	pen.line(glass, InkPen.INK, pen.line_w, -1.0, true)
	if d.extra == 1:
		pen.shape(disc(Vector2(0, -h * 0.68), w * 0.2), Color("#f4ecd8"), false)
		pen.dot(Vector2(0, -h * 0.68), w * 0.11, d.color_2, 14)
		pen.dot(Vector2(0, -h * 0.68), w * 0.055, InkPen.INK, 10)


## A lamp on a chain (hanging) or a post. extra 0: a cage, 1: a globe, 2: a cone of light.
static func _lamp(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = minf(w * 0.42, h * 0.24)
	var c: Vector2 = Vector2(0, -h + r * 1.15)
	pen.line([Vector2.ZERO, c + Vector2(0, r)], InkPen.INK, pen.line_w * 3.2)
	pen.line([Vector2.ZERO, c + Vector2(0, r)], d.color, pen.line_w * 1.3)
	if d.extra == 1:
		pen.shape(disc(c, r), d.color_2, false)
		pen.dot(c, r * 0.62, d.color_2.lightened(0.6), 16)
	else:
		pen.shape([c + Vector2(-r * 0.55, r * 0.8), c + Vector2(-r * 0.8, -r * 0.5), c + Vector2(0, -r * 1.1), c + Vector2(r * 0.8, -r * 0.5), c + Vector2(r * 0.55, r * 0.8)], d.color_2, false)
		pen.dot(c + Vector2(0, -r * 0.1), r * 0.36, d.color_2.lightened(0.7), 12)
		for x: float in [-0.35, 0.35]:
			pen.line([c + Vector2(r * x * 0.8, r * 0.8), c + Vector2(r * x, -r * 0.8)], InkPen.INK, pen.line_w)
	pen.shape(box(c.x - r * 0.7, c.y + r * 0.72, c.x + r * 0.7, c.y + r * 1.0), d.color)


## Traces with a pad at each end, branching up from the root. extra 1: chips.
static func _circuit(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var lines: Array[PackedVector2Array] = []
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var tall: float = h * (1.0 - 0.45 * absf(s)) * pen.rng.randf_range(0.8, 1.0)
		var x0: float = s * w * 0.2
		var x1: float = s * w * 0.46
		var y: float = -tall * pen.rng.randf_range(0.25, 0.5)
		lines.append(PackedVector2Array([Vector2(x0, 0), Vector2(x0, y), Vector2(x1, y - absf(x1 - x0)), Vector2(x1, minf(-tall, y - absf(x1 - x0) - 6.0))]))
	for ink: bool in [true, false]:
		for i: int in lines.size():
			pen.line(lines[i], InkPen.INK if ink else (d.color if i % 2 else d.color_2), pen.line_w * (3.4 if ink else 1.5))
	for i: int in lines.size():
		var e: Vector2 = lines[i][-1]
		var r: float = w * 0.045 + 2.0
		if d.extra == 1 and i % 2 == 0:
			pen.shape(box(e.x - r * 2.0, e.y - r * 1.6, e.x + r * 2.0, e.y + r * 1.6), d.color.darkened(0.6), false)
			pen.dot(e, r * 0.8, d.color_2.lightened(0.4))
		else:
			pen.dot(e, r + pen.line_w, InkPen.INK, 10)
			pen.dot(e, r, (d.color if i % 2 else d.color_2).lightened(0.4), 10)


## A desk with a screen. extra 1: an eye on it, 2: cracked, 3: a face of numbers.
static func _console(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	pen.shape([Vector2(-w * 0.4, 0), Vector2(-w * 0.5, -h * 0.36), Vector2(w * 0.5, -h * 0.36), Vector2(w * 0.4, 0)], d.color)
	pen.shape(box(-w * 0.44, -h, w * 0.44, -h * 0.4, h * 0.08), d.color.darkened(0.25))
	var s: PackedVector2Array = box(-w * 0.36, -h * 0.93, w * 0.36, -h * 0.48, h * 0.05)
	pen.shape(s, d.color_2.darkened(0.75), false)
	match d.extra:
		0, 2:
			var wave: PackedVector2Array = []
			for i: int in 13:
				wave.append(Vector2(lerpf(-0.32, 0.32, i / 12.0) * w, -h * 0.7 + sin(i * 1.7) * h * 0.13 * pen.rng.randf_range(0.3, 1.0)))
			pen.line(wave, d.color_2, pen.line_w * 1.5)
			if d.extra == 2:
				for a: float in [0.3, 1.5, 2.8, 4.1, 5.3]:
					pen.line([Vector2(w * 0.1, -h * 0.72), Vector2(w * 0.1, -h * 0.72) + Vector2.from_angle(a) * h * 0.2], Color.WHITE, pen.line_w * 0.8, 0.5)
		1:
			pen.fill(leaf(Vector2(-w * 0.26, -h * 0.7), 0.0, w * 0.52, h * 0.44, 0.0, 12), d.color_2)
			pen.dot(Vector2(0, -h * 0.7), h * 0.11, InkPen.INK, 12)
			pen.dot(Vector2(h * 0.03, -h * 0.73), h * 0.03, Color.WHITE)
		3:
			for y: int in 4:
				var x: float = -w * 0.3
				while x < w * 0.26:
					var long: float = w * pen.rng.randf_range(0.03, 0.13)
					pen.line([Vector2(x, -h * (0.55 + y * 0.1)), Vector2(minf(x + long, w * 0.31), -h * (0.55 + y * 0.1))], d.color_2, pen.line_w * 1.2)
					x += long + w * 0.05
	for i: int in d.count:
		pen.dot(Vector2(spread(i, d.count) * w * 0.34, -h * 0.2), h * 0.035 + 1.0, [d.color_2, Color("#ff4a5a"), Color("#ffd23f")][i % 3])


## Tubes that are also bones: ribbed all the way up, bowed. extra 1: a spine down the middle.
static func _biopipe(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var order: Array = range(d.count)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(spread(a, d.count)) > absf(spread(b, d.count)))
	for i: int in order:
		var s: float = spread(i, d.count)
		var fat: float = w * (0.5 if d.count == 1 else 0.72 / d.count)
		var side: float = s if d.count > 1 else 1.0
		var mid: PackedVector2Array = []
		for j: int in 21:
			var k: float = j / 20.0
			mid.append(Vector2(s * w * 0.36 + side * d.curl * w * 0.5 * sin(PI * k), -h * k))
		var c: Color = d.color if i % 2 == 0 else d.color.darkened(0.2)
		pen.shape(around(mid, func(k: float) -> float: return fat * 0.5 * (0.8 + 0.34 * pow(absf(k - 0.5) * 2.0, 2.0) + (0.07 if int(k * 20.0) % 2 else -0.07))), c)
		for j: int in range(1, 20):
			var t: Vector2 = (mid[j + 1] - mid[j - 1]).normalized().orthogonal() * fat * 0.4
			pen.line([mid[j] - t, mid[j] + Vector2(0, fat * 0.12), mid[j] + t], InkPen.INK, pen.line_w * 0.8)
			if j % 2 == 0:
				pen.line([mid[j] - t * 0.7 + Vector2(0, -fat * 0.1), mid[j] - t * 0.1 + Vector2(0, -fat * 0.02)], d.color_2, pen.line_w * 1.2)
	if d.extra == 1:
		for j: int in 9:
			var y: float = -h * (j + 0.5) / 9.0
			pen.shape([Vector2(-w * 0.13, y - h * 0.02), Vector2(0, y - h * 0.045), Vector2(w * 0.13, y - h * 0.02), Vector2(w * 0.06, y + h * 0.04), Vector2(-w * 0.06, y + h * 0.04)], d.color_2, false, pen.line_w * 0.8)


## A long smooth face, asleep in the wall, tubes at its mouth. extra 1: the eyes are lit.
static func _mask(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for s: float in [-1.0, -0.4, 0.4, 1.0]:  # tubes
		var t: PackedVector2Array = arc(Vector2(s * w * 0.12, -h * 0.24), PI / 2 - s * 0.5, h * 0.3, s * 0.7, 8)
		pen.line(t, InkPen.INK, w * 0.09 + pen.line_w * 2.0)
		pen.line(t, d.color_2, w * 0.09)
	var o: PackedVector2Array = [Vector2(-w * 0.14, -h * 0.14), Vector2(-w * 0.34, -h * 0.34), Vector2(-w * 0.42, -h * 0.6), Vector2(-w * 0.36, -h * 0.86), Vector2(-w * 0.14, -h),
		Vector2(w * 0.14, -h), Vector2(w * 0.36, -h * 0.86), Vector2(w * 0.42, -h * 0.6), Vector2(w * 0.34, -h * 0.34), Vector2(w * 0.14, -h * 0.14)]
	pen.shape(smooth(o), d.color)
	for s: float in [-1.0, 1.0]:
		pen.shape(leaf(Vector2(s * w * 0.07, -h * 0.5), -PI / 2 + s * 1.15, w * 0.28, w * 0.15, -s * 0.2, 8), d.color_2.lightened(0.4) if d.extra == 1 else InkPen.INK, false)
		pen.line(arc(Vector2(s * w * 0.24, -h * 0.3), -PI / 2 + s * 0.2, h * 0.16, s * 0.5, 6), InkPen.INK, pen.line_w)
	pen.line([Vector2(-w * 0.02, -h * 0.52), Vector2(-w * 0.05, -h * 0.36), Vector2(w * 0.04, -h * 0.35)], InkPen.INK, pen.line_w)
	pen.line([Vector2(-w * 0.12, -h * 0.25), Vector2(0, -h * 0.27), Vector2(w * 0.12, -h * 0.25)], InkPen.INK, pen.line_w * 1.8)
	for j: int in 4:  # ridges over the brow
		pen.line(arc(Vector2(-w * (0.3 - j * 0.045), -h * (0.68 + j * 0.07)), -0.55, w * (0.62 - j * 0.09), 1.1, 9), InkPen.INK, pen.line_w * 0.8)


## Leathery eggs, open at the top. extra 1: lit inside, 2: something looks out.
static func _egg(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var k: float = 1.0 - 0.25 * absf(s) - (0.0 if d.count == 1 else pen.rng.randf_range(0.0, 0.15))
		var half: float = w * (0.42 if d.count == 1 else 0.55 / d.count) * k
		var tall: float = h * k
		var x: float = s * w * 0.33
		for a: float in [-0.5, 0.5]:  # the far petals
			pen.shape(leaf(Vector2(x, -tall * 0.6), -PI / 2 + a * 0.6, tall * 0.38, half * 0.7, a), d.color.darkened(0.35), false)
		if d.extra > 0:
			pen.dot(Vector2(x, -tall * 0.74), half * 0.5, d.color_2, 12)
			pen.dot(Vector2(x, -tall * 0.74), half * 0.26, d.color_2.lightened(0.7), 10)
		if d.extra == 2:
			pen.fill([Vector2(x - half * 0.08, -tall * 0.74), Vector2(x, -tall * 0.86), Vector2(x + half * 0.08, -tall * 0.74), Vector2(x, -tall * 0.62)], InkPen.INK)
		var o: PackedVector2Array = [Vector2(x - half * 0.6, 0), Vector2(x - half, -tall * 0.3), Vector2(x - half * 0.86, -tall * 0.6), Vector2(x - half * 0.55, -tall * 0.78), Vector2(x - half * 0.2, -tall * 0.6),
			Vector2(x + half * 0.05, -tall * 0.54), Vector2(x + half * 0.3, -tall * 0.62), Vector2(x + half * 0.6, -tall * 0.8), Vector2(x + half * 0.88, -tall * 0.58), Vector2(x + half, -tall * 0.3), Vector2(x + half * 0.6, 0)]
		pen.shape(smooth(o), d.color)
		for v: float in [-0.5, 0.0, 0.5]:
			pen.line(arc(Vector2(x + v * half, -tall * 0.05), -PI / 2 + v * 0.5, tall * 0.45, -v * 1.2, 6), d.color_2 if d.extra == 0 else InkPen.INK, pen.line_w * 1.1, 0.8)


## A ring with blades in it. extra 1: lit from behind.
static func _turbine(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = w * 0.5
	var c: Vector2 = Vector2(0, -h + r)
	pen.shape(box(-w * 0.32, -h * 0.2, w * 0.32, 0.0, w * 0.05), d.color.darkened(0.25))
	pen.shape(disc(c, r, 28), d.color)
	pen.shape(disc(c, r * 0.8, 24), d.color_2.lightened(0.2) if d.extra == 1 else InkPen.INK.lightened(0.1), false)
	for i: int in d.count:
		pen.shape(leaf(c, TAU * i / d.count + 0.2, r * 0.78, r * 2.6 / d.count, 0.7, 7), d.color_2 if d.extra == 0 else d.color.darkened(0.45), false, pen.line_w * 0.8)
	pen.shape(disc(c, r * 0.2, 12), d.color)
	for i: int in 8:
		pen.dot(c + Vector2.from_angle(TAU * i / 8 + 0.2) * r * 0.9, r * 0.035 + 1.0, InkPen.INK, 6)


## `count` chains side by side. extra 1: hooks at the ends.
static func _chain(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var x: float = spread(i, d.count) * w * 0.36
		var long: float = h * (1.0 if d.count == 1 else pen.rng.randf_range(0.6, 1.0))
		var r: float = minf(w * 0.12, w * 0.3 / d.count)
		var y: float = -r
		var j: int = 0
		while y > -long + r * 3.0:
			var link: PackedVector2Array = []
			for k: int in 12:
				link.append(Vector2(x, y) + Vector2.from_angle(TAU * k / 12) * Vector2(r * (1.0 if j % 2 == 0 else 0.35), r * 1.25))
			pen.line(link, InkPen.INK, r * 0.55 + pen.line_w * 1.4, -1.0, true)
			pen.line(link, d.color if j % 2 == 0 else d.color_2, r * 0.45, -1.0, true)
			y -= r * 1.75
			j += 1
		if d.extra == 1:
			var hook: PackedVector2Array = arc(Vector2(x, y + r), -PI / 2 - 0.2, r * 6.0, 4.4, 12)
			pen.shape(limb(hook, r * 0.9, r * 0.2), d.color_2)


## A braced beam. extra 1: lights along it.
static func _girder(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var half: float = w * 0.42
	var rail: float = w * 0.16
	var step: float = h / d.count
	for i: int in d.count:
		var y: float = -step * i
		for s: float in [-1.0, 1.0]:
			var l: PackedVector2Array = [Vector2(-half * s, y), Vector2(half * s, y - step)]
			pen.line(l, InkPen.INK, rail * 0.6 + pen.line_w * 1.8)
			pen.line(l, d.color.darkened(0.25), rail * 0.6)
	for s: float in [-1.0, 1.0]:
		pen.shape(box(s * half - rail * 0.5, -h, s * half + rail * 0.5, 0.0), d.color)
	for i: int in d.count + 1:
		var y: float = clampf(-step * i, -h + rail * 0.3, -rail * 0.3)
		pen.shape(box(-half - rail * 0.6, y - rail * 0.3, half + rail * 0.6, y + rail * 0.3), d.color.lightened(0.15), false)
		for s: float in [-1.0, 1.0]:
			pen.dot(Vector2(s * half, y), rail * 0.2, d.color_2 if d.extra == 1 else InkPen.INK, 8)


# ---------------- the castles ----------------

## A stone column with a foot and a capital. extra 1: snapped off, 2: twisted.
static func _pillar(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var top: float = -h if d.extra != 1 else -h * pen.rng.randf_range(0.6, 0.85)
	var r: float = w * 0.3
	var shaft: PackedVector2Array = [Vector2(-r, -h * 0.05), Vector2(-r * 0.88, top + h * 0.06)]
	if d.extra == 1:
		shaft.append_array(PackedVector2Array([Vector2(-r * 0.5, top - h * 0.02), Vector2(-r * 0.1, top + h * 0.05), Vector2(r * 0.4, top - h * 0.05)]))
	shaft.append_array(PackedVector2Array([Vector2(r * 0.88, top + h * 0.06), Vector2(r, -h * 0.05)]))
	pen.shape(shaft, d.color)
	if d.extra == 2:
		for i: int in range(1, 9):
			var y: float = lerpf(-h * 0.08, top + h * 0.08, i / 9.0)
			pen.line([Vector2(-r * 0.92, y), Vector2(0, y - h * 0.02), Vector2(r * 0.92, y - h * 0.06)], InkPen.INK, pen.line_w)
	else:
		for x: float in [-0.45, 0.0, 0.45]:
			pen.line([Vector2(r * x, -h * 0.08), Vector2(r * x * 0.9, top + h * 0.09)], InkPen.INK, pen.line_w * 0.8)
	for i: int in 2:
		var k: float = 1.0 - i * 0.22
		pen.shape(box(-w * 0.5 * k, -h * 0.03 * (i + 1), w * 0.5 * k, -h * 0.03 * i), d.color_2)
		if d.extra != 1:
			pen.shape(box(-w * 0.5 * k, -h + h * 0.03 * i, w * 0.5 * k, -h + h * 0.03 * (i + 1)), d.color_2)


## A flame on a candle's end.
static func _candle(pen: InkPen, foot: Vector2, r: float, tall: float, wax: Color, fire: Color) -> void:
	pen.shape([foot + Vector2(-r, 0), foot + Vector2(-r, -tall), foot + Vector2(-r * 0.3, -tall * 0.93), foot + Vector2(r, -tall), foot + Vector2(r, 0)], wax, false, pen.line_w * 0.8)
	var at: Vector2 = foot + Vector2(0, -tall)
	pen.dot(at + Vector2(0, -r * 1.6), r * 2.6, Color(fire, 0.22), 14)
	pen.shape([at, at + Vector2(-r * 0.9, -r * 1.2), at + Vector2(0, -r * 3.6), at + Vector2(r * 0.9, -r * 1.2)], fire, false, pen.line_w * 0.7)


## Candles on the floor. extra 1: on a branched stand.
static func _candles(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	if d.extra == 1:
		pen.line([Vector2.ZERO, Vector2(0, -h * 0.72)], InkPen.INK, w * 0.09 + pen.line_w * 2.0)
		pen.line([Vector2.ZERO, Vector2(0, -h * 0.72)], d.color_2, w * 0.09)
		pen.shape([Vector2(-w * 0.28, 0), Vector2(-w * 0.1, -h * 0.07), Vector2(w * 0.1, -h * 0.07), Vector2(w * 0.28, 0)], d.color_2)
	for i: int in d.count:
		var s: float = spread(i, d.count)
		if d.extra == 1:
			var cup: Vector2 = Vector2(s * w * 0.44, -h * (0.78 - 0.1 * absf(s)))
			var arm: PackedVector2Array = [Vector2(0, -h * 0.5), Vector2(s * w * 0.3, -h * 0.5), Vector2(cup.x, -h * 0.58), cup]
			pen.line(arm, InkPen.INK, w * 0.06 + pen.line_w * 2.0)
			pen.line(arm, d.color_2, w * 0.06)
			_candle(pen, cup, w * 0.045, h * 0.12, d.color, Color("#ffd24a"))
		else:
			_candle(pen, Vector2(s * w * 0.42, 0), w * 0.3 / d.count, h * pen.rng.randf_range(0.3, 0.8), d.color, Color("#ffd24a"))


## A winged stone thing crouched on an edge.
static func _gargoyle(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for side: float in [1.0, -1.0]:
		var root: Vector2 = Vector2(side * w * 0.06, -h * 0.52)
		pen.shape([root, Vector2(side * w * 0.24, -h * 0.98), Vector2(side * w * 0.5, -h * 0.8), Vector2(side * w * 0.42, -h * 0.62),
			Vector2(side * w * 0.46, -h * 0.4), Vector2(side * w * 0.32, -h * 0.45), Vector2(side * w * 0.24, -h * 0.26)], d.color_2)
		pen.line([root, Vector2(side * w * 0.42, -h * 0.62)], InkPen.INK, pen.line_w)
		pen.line([root, Vector2(side * w * 0.32, -h * 0.45)], InkPen.INK, pen.line_w)
	pen.shape(blob(pen, Vector2(0, -h * 0.32), Vector2(w * 0.17, h * 0.24), 0.05), d.color)
	for side: float in [-1.0, 1.0]:
		pen.shape(limb([Vector2(side * w * 0.1, -h * 0.3), Vector2(side * w * 0.25, -h * 0.22), Vector2(side * w * 0.13, -h * 0.02)], w * 0.13, w * 0.09), d.color)
		pen.shape([Vector2(side * w * 0.06, -h * 0.74), Vector2(side * w * 0.17, -h * 0.94), Vector2(side * w * 0.14, -h * 0.68)], d.color_2, false)
	pen.shape(blob(pen, Vector2(0, -h * 0.62), Vector2(w * 0.14, h * 0.13), 0.05), d.color)
	for side: float in [-1.0, 1.0]:
		pen.dot(Vector2(side * w * 0.055, -h * 0.65), w * 0.03, Color("#ffd24a") if d.extra == 1 else InkPen.INK, 8)
	pen.line([Vector2(-w * 0.07, -h * 0.56), Vector2(-w * 0.02, -h * 0.53), Vector2(w * 0.02, -h * 0.56), Vector2(w * 0.07, -h * 0.53)], InkPen.INK, pen.line_w)


## A ring of candles on a chain (drawn upside down: it hangs).
static func _chandelier(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var y: float = -h * 0.74
	for x: float in [-0.44, 0.0, 0.44]:
		pen.line([Vector2(0, -h * 0.36), Vector2(x * w, y)], InkPen.INK, pen.line_w * 1.6)
	pen.line([Vector2.ZERO, Vector2(0, -h * 0.4)], InkPen.INK, pen.line_w * 3.0)
	pen.line([Vector2.ZERO, Vector2(0, -h * 0.4)], d.color, pen.line_w * 1.2)
	var rim: PackedVector2Array = []
	for i: int in 20:
		rim.append(Vector2(0, y) + Vector2.from_angle(TAU * i / 20) * Vector2(w * 0.48, h * 0.075))
	pen.shape(rim, d.color)
	pen.shape([Vector2(-w * 0.16, y - h * 0.05), Vector2(0, -h), Vector2(w * 0.16, y - h * 0.05)], d.color)
	for i: int in d.count:
		var foot: Vector2 = Vector2(spread(i, d.count) * w * 0.42, y)
		var r: float = w * 0.022
		# (it's mirrored, so the candles point down the picture to stand up in the world)
		pen.shape(box(foot.x - r, foot.y, foot.x + r, foot.y + h * 0.12), d.color_2, false, pen.line_w * 0.7)
		pen.dot(foot + Vector2(0, h * 0.16), r * 3.6, Color(1.0, 0.82, 0.3, 0.22), 12)
		pen.shape([foot + Vector2(0, h * 0.12), foot + Vector2(-r, h * 0.145), foot + Vector2(0, h * 0.21), foot + Vector2(r, h * 0.145)], Color("#ffd24a"), false, pen.line_w * 0.6)


## A long cloth with a sign on it. extra 1: torn.
static func _banner(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: PackedVector2Array = [Vector2(-w * 0.42, 0)]
	if d.extra == 1:
		for i: int in 8:
			o.append(Vector2(lerpf(-0.42, 0.42, i / 7.0) * w, -h * (pen.rng.randf_range(0.8, 1.0) if i % 2 == 0 else pen.rng.randf_range(0.5, 0.72))))
	else:
		o.append_array(PackedVector2Array([Vector2(-w * 0.4, -h * 0.98), Vector2(0, -h * 0.84), Vector2(w * 0.4, -h * 0.98)]))
	o.append(Vector2(w * 0.42, 0))
	pen.shape(o, d.color)
	for x: float in [-0.32, 0.32]:
		pen.line([Vector2(w * x, -h * 0.02), Vector2(w * x, -h * 0.48)], d.color_2, pen.line_w * 1.6)
	var c: Vector2 = Vector2(0, -h * 0.3)  # a bat
	pen.fill([c, c + Vector2(w * 0.12, h * 0.05), c + Vector2(w * 0.28, h * 0.03), c + Vector2(w * 0.2, -h * 0.03), c + Vector2(w * 0.08, -h * 0.02), c + Vector2(0, -h * 0.07),
		c + Vector2(-w * 0.08, -h * 0.02), c + Vector2(-w * 0.2, -h * 0.03), c + Vector2(-w * 0.28, h * 0.03), c + Vector2(-w * 0.12, h * 0.05)], d.color_2)
	pen.shape(box(-w * 0.5, -h * 0.025, w * 0.5, 0.0), d.color_2, false)


## A coffin on end. extra 1: open, with somebody awake in it.
static func _coffin(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: Callable = func(k: float) -> PackedVector2Array:
		var c: Vector2 = Vector2(0, -h * 0.5)
		return PackedVector2Array([c + Vector2(-0.26 * w, 0.5 * h) * k, c + Vector2(-0.5 * w, -0.24 * h) * k, c + Vector2(-0.24 * w, -0.5 * h) * k,
			c + Vector2(0.24 * w, -0.5 * h) * k, c + Vector2(0.5 * w, -0.24 * h) * k, c + Vector2(0.26 * w, 0.5 * h) * k])
	pen.shape(o.call(1.0), d.color)
	if d.extra == 1:
		pen.fill(o.call(0.8), InkPen.INK)
		for x: float in [-0.09, 0.09]:
			pen.shape([Vector2((x - 0.05) * w, -h * 0.7), Vector2((x + 0.05) * w, -h * 0.72), Vector2(x * w, -h * 0.67)], Color("#ff3b4a"), false, 1.0)
	else:
		pen.line(o.call(0.82), InkPen.INK, pen.line_w, -1.0, true)
		pen.shape(box(-w * 0.05, -h * 0.82, w * 0.05, -h * 0.4), d.color_2, false)
		pen.shape(box(-w * 0.18, -h * 0.71, w * 0.18, -h * 0.65), d.color_2, false)


## An empty suit of armour with a long spear.
static func _armour(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	pen.line([Vector2(w * 0.4, 0), Vector2(w * 0.4, -h * 0.9)], InkPen.INK, pen.line_w * 3.0)
	pen.line([Vector2(w * 0.4, 0), Vector2(w * 0.4, -h * 0.9)], d.color_2, pen.line_w * 1.2)
	pen.shape([Vector2(w * 0.31, -h * 0.86), Vector2(w * 0.4, -h), Vector2(w * 0.49, -h * 0.86)], d.color)
	for side: float in [-1.0, 1.0]:
		pen.shape([Vector2(side * w * 0.05, -h * 0.4), Vector2(side * w * 0.24, -h * 0.4), Vector2(side * w * 0.2, -h * 0.05), Vector2(side * w * 0.3, 0), Vector2(side * w * 0.07, 0)], d.color)
		pen.shape(limb([Vector2(side * w * 0.25, -h * 0.66), Vector2(side * w * 0.36, -h * 0.5), Vector2(w * (0.36 if side > 0.0 else -0.28), -h * 0.38)], w * 0.13, w * 0.1), d.color)
	pen.shape([Vector2(-w * 0.26, -h * 0.7), Vector2(w * 0.26, -h * 0.7), Vector2(w * 0.17, -h * 0.36), Vector2(-w * 0.17, -h * 0.36)], d.color)
	pen.line([Vector2(0, -h * 0.69), Vector2(0, -h * 0.38)], InkPen.INK, pen.line_w)
	for side: float in [-1.0, 1.0]:
		pen.shape(blob(pen, Vector2(side * w * 0.27, -h * 0.68), Vector2(w * 0.11, h * 0.05), 0.04), d.color_2)
	pen.shape([Vector2(-w * 0.13, -h * 0.72), Vector2(-w * 0.15, -h * 0.84), Vector2(0, -h * 0.92), Vector2(w * 0.15, -h * 0.84), Vector2(w * 0.13, -h * 0.72)], d.color)
	pen.line([Vector2(-w * 0.1, -h * 0.81), Vector2(w * 0.1, -h * 0.81)], InkPen.INK, pen.line_w * 2.4)
	if d.extra == 1:
		pen.line([Vector2(-w * 0.07, -h * 0.81), Vector2(w * 0.07, -h * 0.81)], Color("#ff3b4a"), pen.line_w * 1.0)
	pen.shape(leaf(Vector2(0, -h * 0.9), -PI / 2 - 0.5, h * 0.16, w * 0.12, -1.0, 7), Color("#d8344a"), false)


## Pointed towers with lit windows.
static func _tower(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var order: Array = range(d.count)
	order.sort_custom(func(a: int, b: int) -> bool: return absf(spread(a, d.count)) > absf(spread(b, d.count)))
	for i: int in order:
		var s: float = spread(i, d.count)
		var r: float = w * (0.5 if d.count == 1 else 0.62 / d.count) * 0.72
		var x: float = s * (w * 0.5 - r * 1.3)
		var tall: float = h * (1.0 - absf(s) * 0.38) * pen.rng.randf_range(0.88, 1.0)
		var eave: float = -tall * 0.68
		pen.shape(box(x - r, eave, x + r, 0.0), d.color)
		pen.shape([Vector2(x - r * 1.35, eave), Vector2(x - r * 0.3, eave - tall * 0.12), Vector2(x, -tall), Vector2(x + r * 0.3, eave - tall * 0.12), Vector2(x + r * 1.35, eave)], d.color_2)
		pen.shape(box(x - r * 1.2, eave, x + r * 1.2, eave + r * 0.35), d.color)
		for j: int in 3:
			if pen.rng.randf() < 0.75:
				var c: Vector2 = Vector2(x + r * pen.rng.randf_range(-0.4, 0.4), lerpf(eave * 0.85, eave * 0.2, j / 2.0))
				pen.shape([c + Vector2(-r * 0.17, r * 0.3), c + Vector2(-r * 0.17, -r * 0.15), c + Vector2(0, -r * 0.45), c + Vector2(r * 0.17, -r * 0.15), c + Vector2(r * 0.17, r * 0.3)], Color("#ffd24a"), false, pen.line_w * 0.8)


## A clock face on a wall. extra 1: cracked, with an eye for a middle.
static func _clock(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = minf(w, h) * 0.5
	var c: Vector2 = Vector2(0, -h + r)
	if h > w * 1.05:
		pen.shape(box(-w * 0.2, -h + r, w * 0.2, 0.0), d.color)
	pen.shape(disc(c, r, 32), d.color)
	pen.shape(disc(c, r * 0.82, 32), d.color_2)
	for i: int in 12:
		var a: float = TAU * i / 12
		pen.line([c + Vector2.from_angle(a) * r * 0.62, c + Vector2.from_angle(a) * r * 0.75], InkPen.INK, pen.line_w * (2.4 if i % 3 == 0 else 1.2))
	pen.line([c, c + Vector2.from_angle(-1.9) * r * 0.62], InkPen.INK, r * 0.07, r * 0.02)
	pen.line([c, c + Vector2.from_angle(-0.7) * r * 0.42], InkPen.INK, r * 0.09, r * 0.03)
	if d.extra == 1:
		pen.line([c + Vector2(r * 0.8, r * 0.1), c + Vector2(r * 0.4, r * 0.22), c + Vector2(r * 0.3, r * 0.5), c + Vector2(-r * 0.05, r * 0.8)], InkPen.INK, pen.line_w * 1.4)
		pen.shape(disc(c, r * 0.24), Color("#ff3fb4"), false)
		pen.dot(c, r * 0.1, InkPen.INK, 12)
	else:
		pen.dot(c, r * 0.07, InkPen.INK, 10)


# ---------------- slime and ferrofluid ----------------

## Goop let go of an edge: a scalloped sheet with drips of all lengths. extra 1: an eye in the longest.
static func _goop(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: PackedVector2Array = [Vector2(-w * 0.5, 0)]
	var longest: Vector2 = Vector2.ZERO
	for i: int in d.count:
		var x0: float = lerpf(-0.5, 0.5, float(i) / d.count) * w
		var x1: float = lerpf(-0.5, 0.5, float(i + 1) / d.count) * w
		var mid: float = (x0 + x1) * 0.5
		var half: float = (x1 - x0) * 0.5
		var long: float = h * pen.rng.randf_range(0.25, 1.0) * (1.0 - absf(mid / w) * 0.7)
		if i == d.count / 2:
			long = h * 0.97
		var r: float = half * pen.rng.randf_range(0.36, 0.5)
		if d.count == 1:
			r = w * 0.14
		long = maxf(long, r * 2.2 + h * 0.08)
		o.append(Vector2(x0 + half * 0.35, -h * 0.07))
		o.append(Vector2(mid - r * 0.55, -h * 0.07 - (long - h * 0.07) * 0.35))
		o.append(Vector2(mid - r * 0.5, -long + r * 2.4))
		for j: int in 7:
			o.append(Vector2(mid, -long + r) + Vector2.from_angle(PI - 0.25 + (PI + 0.5) * j / 6.0) * r)
		o.append(Vector2(mid + r * 0.5, -long + r * 2.4))
		o.append(Vector2(mid + r * 0.55, -h * 0.07 - (long - h * 0.07) * 0.35))
		o.append(Vector2(x1 - half * 0.35, -h * 0.07))
		if long > -longest.y:
			longest = Vector2(mid, -long)
	o.append(Vector2(w * 0.5, 0))
	o = smooth(o)
	pen.shape(o, d.color)
	for i: int in d.count:  # the shine
		var x: float = lerpf(-0.5, 0.5, (i + 0.42) / d.count) * w
		pen.line([Vector2(x, -h * 0.06), Vector2(x, -h * pen.rng.randf_range(0.12, 0.2))], d.color_2, w * 0.05 / sqrt(d.count))
	if d.extra == 1:
		var r: float = w * 0.5 / d.count
		pen.shape(disc(longest + Vector2(0, r * 0.7), r * 0.5), Color("#fff3e0"), false)
		pen.dot(longest + Vector2(0, r * 0.7), r * 0.2, InkPen.INK, 10)


## A heap of bubbles, or beads in a row (extra 1).
static func _bubbles(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var k: float = float(i) / maxi(1, d.count - 1)
		var r: float = minf(w, h) * pen.rng.randf_range(0.14, 0.32)
		var c: Vector2 = Vector2(pen.rng.randf_range(-0.5, 0.5) * (w - r * 2.0) * (0.35 + 0.65 * k), -r - (h - r * 2.0) * (1.0 - k) * pen.rng.randf_range(0.6, 1.0))
		if d.extra == 1:
			r = minf(w * 0.5, h * 0.7 / d.count) * (1.0 - 0.6 * k)
			c = Vector2(sin(k * 3.0) * w * 0.12, -h * 0.05 - (h * 0.92) * k)
		pen.shape(disc(c, r, 22), d.color if i % 3 else d.color_2)
		pen.line(arc(c + Vector2.from_angle(-2.7) * r * 0.68, -PI * 0.36, r * 0.7, 0.9, 6), Color(1, 1, 1, 0.9), r * 0.16, r * 0.06)
		pen.dot(c + Vector2(-r * 0.52, r * 0.1), r * 0.07, Color.WHITE, 8)


## Ferrofluid: a drop pulled into spikes, each ringed by smaller ones, shiny. count: spikes. extra 1: a flat lawn of them.
static func _ferro(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: PackedVector2Array = [Vector2(-w * 0.5, 0)]
	var tips: Array[Vector2] = []
	var feet: Array[Vector2] = []
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var lawn: bool = d.extra == 1 or d.count == 1
		var a: float = -PI / 2 + (0.0 if lawn else s * 1.25)
		var out: Vector2 = Vector2.from_angle(a)
		var foot: Vector2 = Vector2(s * w * 0.42, -h * 0.12) if lawn else Vector2(out.x * w * 0.24, out.y * h * 0.36)
		var tip: Vector2 = Vector2(foot.x, -h * pen.rng.randf_range(0.65, 1.0)) if lawn else Vector2(out.x * w * 0.5, out.y * h * pen.rng.randf_range(0.86, 1.0))
		var wide: Vector2 = out.orthogonal() * -1.0 * (w * (0.42 / d.count if lawn else 0.5 / d.count))
		if d.count == 1:
			wide = Vector2(w * 0.32, 0)
		# concave sides, so it looks pulled
		o.append(foot - wide)
		o.append(foot.lerp(tip, 0.22) - wide * 0.55)
		o.append(foot.lerp(tip, 0.55) - wide * 0.22)
		o.append(tip)
		o.append(foot.lerp(tip, 0.55) + wide * 0.22)
		o.append(foot.lerp(tip, 0.22) + wide * 0.55)
		o.append(foot + wide)
		tips.append(tip)
		feet.append(foot)
	o.append(Vector2(w * 0.5, 0))
	pen.shape(o, d.color)
	for i: int in tips.size():  # colour running up each spike, and a hard shine
		var side: Vector2 = Vector2(-1, 0) * w * 0.05 / sqrt(d.count)
		pen.line([feet[i].lerp(tips[i], 0.1) - side, feet[i].lerp(tips[i], 0.8)], d.color_2, w * 0.13 / sqrt(d.count), 1.0)
		pen.line([feet[i].lerp(tips[i], 0.12) + side * 1.4, feet[i].lerp(tips[i], 0.62) + side * 0.3], Color(1, 1, 1, 0.95), w * 0.04 / sqrt(d.count), 1.0)


# ---------------- big trees, cliffs and the beach ----------------

## Shelf fungus: half discs sticking out to both sides of the root's line, one over another.
static func _bracket(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var k: float = 1.0 - 0.45 * float(i) / maxi(1, d.count)
		var y: float = -h * (float(i) + 0.25) / d.count
		var tall: float = minf(h / d.count * 1.15, w * 0.34) * k
		var x: float = 0.0 if d.count == 1 else (1.0 if i % 2 else -1.0) * w * 0.1
		var half: float = w * 0.5 * k
		pen.shape([Vector2(x - half * 0.86, y), Vector2(x - half * 0.4, y + tall * 0.24), Vector2(x + half * 0.4, y + tall * 0.24), Vector2(x + half * 0.86, y)], d.color_2.lightened(0.25))
		var cap: PackedVector2Array = []
		for j: int in 13:
			var a: float = PI + PI * j / 12.0
			cap.append(Vector2(x + cos(a) * half, y + sin(a) * tall * 0.72 * pen.rng.randf_range(0.95, 1.05)))
		pen.shape(cap, d.color)
		for j: int in 2:
			var band: PackedVector2Array = []
			for q: int in 9:
				var a: float = PI + PI * (q + 1) / 10.0
				band.append(Vector2(x + cos(a) * half * (0.8 - j * 0.25), y + sin(a) * tall * (0.54 - j * 0.2)))
			pen.line(band, d.color_2, pen.line_w * 1.8)


## A cliff pine: a bent trunk with flat shelves of needles. extra 1: straight and pointed.
static func _pine(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var mid: PackedVector2Array = arc(Vector2.ZERO, -PI / 2 + (0.0 if d.extra == 1 else -d.curl * 0.7), h * 0.96, 0.0 if d.extra == 1 else d.curl * 1.3, 14)
	var o: PackedVector2Array = limb(mid, w * 0.1, w * 0.025)
	pen.shape(o, d.color_2)
	for i: int in d.count:
		var k: float = float(i) / maxi(1, d.count - 1)
		var j: int = clampi(roundi(lerpf(4.0 if d.extra != 1 else 2.0, 13.0, k)), 0, 13)
		var side: float = 0.0 if d.extra == 1 or i == d.count - 1 else (1.0 if i % 2 else -1.0)
		var half: float = w * (lerpf(0.46, 0.12, k) if d.extra == 1 else pen.rng.randf_range(0.2, 0.3))
		var c: Vector2 = mid[j] + Vector2(side * half * 0.75, -h * 0.01)
		if side != 0.0:
			pen.line([mid[maxi(0, j - 1)], c], InkPen.INK, w * 0.035 + pen.line_w)
		var thick: float = h * (0.11 if d.extra == 1 else 0.075)
		var crown: PackedVector2Array = [c + Vector2(-half, thick * 0.35)]
		for q: int in 7:
			var x: float = lerpf(-0.85, 0.85, q / 6.0)
			crown.append(c + Vector2(half * x, -thick * sqrt(1.0 - x * x) * (1.0 if q % 2 else 0.7)))
		crown.append(c + Vector2(half, thick * 0.35))
		for q: int in 6:
			crown.append(c + Vector2(half * lerpf(0.75, -0.75, q / 5.0), thick * (0.2 if q % 2 else 0.6)))
		pen.shape(crown, d.color if i % 2 else d.color.lightened(0.14))


## A thin fall of water, breaking up as it goes.
static func _stream(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var o: PackedVector2Array = [Vector2(-w * 0.16, 0)]
	for i: int in range(1, 9):
		o.append(Vector2(-w * lerpf(0.16, 0.36, i / 8.0) * pen.rng.randf_range(0.8, 1.1), -h * i / 8.0 * 0.96))
	for i: int in range(8, 0, -1):
		o.append(Vector2(w * lerpf(0.16, 0.36, i / 8.0) * pen.rng.randf_range(0.8, 1.1), -h * (i - 0.4) / 8.0 * 0.96))
	o.append(Vector2(w * 0.16, 0))
	pen.shape(o, d.color, false, pen.line_w * 0.7)
	for i: int in d.count:
		var x: float = spread(i, d.count) * w * 0.17
		var from: float = pen.rng.randf_range(0.02, 0.4)
		pen.line([Vector2(x, -h * from), Vector2(x * 1.4, -h * minf(0.93, from + pen.rng.randf_range(0.25, 0.5)))], d.color_2, pen.line_w * 1.4, 1.0)
	for i: int in 6:
		pen.shape(disc(Vector2(pen.rng.randf_range(-0.4, 0.4) * w, -h * pen.rng.randf_range(0.93, 0.99)), w * pen.rng.randf_range(0.06, 0.12), 12), d.color_2, false, pen.line_w * 0.6)


## A palm. extra 1: nuts under the crown.
static func _palm(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var mid: PackedVector2Array = arc(Vector2(-d.curl * w * 0.3, 0), -PI / 2 + d.curl * 0.9, h * 0.8, -d.curl * 0.8, 14)
	pen.shape(limb(mid, w * 0.1, w * 0.05), d.color_2)
	for j: int in range(1, 13):
		var t: Vector2 = (mid[j + 1] - mid[j - 1]).normalized().orthogonal() * w * lerpf(0.045, 0.024, j / 13.0)
		pen.line([mid[j] - t, mid[j] + t], InkPen.INK, pen.line_w * 0.8)
	var top: Vector2 = mid[-1]
	for i: int in d.count:
		var s: float = spread(i, d.count)
		var a: float = -PI / 2 + s * 1.75
		var frond: PackedVector2Array = arc(top, a, w * 0.5 * pen.rng.randf_range(0.85, 1.05), signf(s + 0.01) * 1.3, 11)
		var saw: PackedVector2Array = []
		for j: int in 11:
			var n: Vector2 = (frond[mini(j + 1, 10)] - frond[maxi(j - 1, 0)]).normalized().orthogonal()
			saw.append(frond[j] + n * w * 0.05 * sin(PI * minf(1.0, j / 10.0 + 0.08)) * (1.0 if j % 2 else 0.55))
		for j: int in range(10, -1, -1):
			var n: Vector2 = (frond[mini(j + 1, 10)] - frond[maxi(j - 1, 0)]).normalized().orthogonal()
			saw.append(frond[j] - n * w * 0.06 * sin(PI * minf(1.0, j / 10.0 + 0.08)) * (1.0 if j % 2 else 0.4))
		pen.shape(saw, d.color if i % 2 else d.color.lightened(0.18), false)
		pen.line(frond, InkPen.INK, pen.line_w * 0.8, 1.0)
	if d.extra == 1:
		for x: float in [-0.04, 0.045, 0.0]:
			pen.shape(disc(top + Vector2(x * w, w * 0.035), w * 0.04), Color("#8a5a34"))


## A seashell: a fan (0), a spiral cone (1), or a star (2).
static func _shell(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	if d.extra == 2:
		var c: Vector2 = Vector2(0, -h * 0.45)
		var o: PackedVector2Array = []
		for i: int in 10:
			o.append(c + Vector2.from_angle(TAU * i / 10 - PI / 2) * Vector2(w, h) * (0.5 if i % 2 == 0 else 0.2))
		pen.shape(smooth(o), d.color)
		for i: int in 5:
			pen.line([c, c + Vector2.from_angle(TAU * i / 5 - PI / 2) * Vector2(w, h) * 0.36], d.color_2, pen.line_w * 1.4, 1.0)
	elif d.extra == 1:
		var x: float = -w * 0.5
		for i: int in d.count:
			var k: float = 1.0 - float(i) / d.count
			var r: float = h * 0.5 * k
			pen.shape(blob(pen, Vector2(x + w * 0.24 * k + w * 0.05, -r), Vector2(w * 0.24 * k + w * 0.03, r), 0.02), d.color if i % 2 == 0 else d.color_2)
			x += w * 0.95 / d.count * (0.7 + k * 0.6)
	else:
		var o: PackedVector2Array = [Vector2(w * 0.1, 0), Vector2(-w * 0.1, 0)]
		for i: int in d.count * 2 + 1:
			var a: float = PI + PI * i / (d.count * 2.0)
			o.append(Vector2(cos(a) * w * 0.5, -h * 0.25 + sin(a) * h * 0.75) * (1.0 if i % 2 else 0.92))
		pen.shape(o, d.color)
		for i: int in d.count:
			var a: float = PI + PI * (i + 0.5) / d.count
			pen.line([Vector2.ZERO, Vector2(cos(a) * w * 0.44, -h * 0.25 + sin(a) * h * 0.66)], d.color_2, pen.line_w * 1.5)


## A long thin boat pulled up, its bow standing high with cloth tied round it.
static func _boat(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	pen.shape([Vector2(-w * 0.44, -h * 0.34), Vector2(-w * 0.3, -h * 0.3), Vector2(w * 0.2, -h * 0.3), Vector2(w * 0.38, -h * 0.5), Vector2(w * 0.48, -h), Vector2(w * 0.5, -h * 0.96),
		Vector2(w * 0.44, -h * 0.36), Vector2(w * 0.3, -h * 0.04), Vector2(-w * 0.3, 0), Vector2(-w * 0.42, -h * 0.1)], d.color)
	pen.line([Vector2(-w * 0.42, -h * 0.24), Vector2(w * 0.24, -h * 0.2), Vector2(w * 0.42, -h * 0.46)], d.color_2, pen.line_w * 2.2)
	for x: float in [-0.26, 0.06]:
		pen.line([Vector2(w * x, -h * 0.3), Vector2(w * x, -h * 0.7)], InkPen.INK, pen.line_w * 1.8)
	pen.shape([Vector2(-w * 0.33, -h * 0.68), Vector2(-w * 0.1, -h * 0.8), Vector2(w * 0.13, -h * 0.68)], d.color_2)
	for i: int in 3:
		pen.shape(leaf(Vector2(w * 0.455, -h * 0.72), PI * 0.5 + 0.35 - i * 0.35, h * 0.34, w * 0.025, 0.2, 6), [Color("#ff4f8f"), Color("#ffd23c"), Color("#3fd8c8")][i], false, pen.line_w * 0.7)


# ---------------- the salt flats ----------------

## A heap of salt, grown in lumps like a cauliflower. count: how many rows. extra 1: with holes in it.
static func _salt(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	var r: float = h / (d.count + 0.9) * 0.72
	for row: int in range(d.count - 1, -1, -1):  # the top first, the lower rows over it
		var k: float = (row + 0.5) / d.count
		var half: float = (w * 0.5 - r) * sqrt(1.0 - k * k * 0.92)
		var many: int = maxi(1, int(half * 2.0 / (r * 1.25)) + 1)
		for i: int in many:
			var at: Vector2 = Vector2(spread(i, many) * half + pen.rng.randf_range(-0.2, 0.2) * r, -r * 0.8 - (h - r * 2.0) * (float(row) / maxi(1, d.count - 1)))
			var lump: PackedVector2Array = blob(pen, at, Vector2.ONE * r * pen.rng.randf_range(0.85, 1.25), 0.14, 9)
			pen.shape(lump, d.color if pen.rng.randf() < 0.72 else d.color_2, i == many - 1, pen.line_w * 0.8)
			pen.line(arc(at + Vector2(-r * 0.5, -r * 0.1), -PI * 0.42, r * 0.7, 1.0, 5), Color(1, 1, 1, 0.75), r * 0.14, 1.0)
	if d.extra == 1:
		for i: int in 2:
			var c: Vector2 = Vector2(spread(i, 2) * w * 0.2, -h * pen.rng.randf_range(0.25, 0.5))
			pen.shape(blob(pen, c, Vector2(r * 0.7, r * 0.95), 0.12), d.color_2.darkened(0.5), false)
			pen.fill(blob(pen, c + Vector2(r * 0.12, r * 0.1), Vector2(r * 0.5, r * 0.72), 0.1), InkPen.INK)


## Plates of crust pushed up against each other, broken edges out. count: how many.
static func _plates(pen: InkPen, d: SceneryBitDef, w: float, h: float) -> void:
	for i: int in d.count:
		var x: float = spread(i, d.count) * w * 0.34
		var wide: float = w / d.count * pen.rng.randf_range(0.9, 1.3)
		var up: float = h * pen.rng.randf_range(0.55, 1.0) * (1.0 - 0.35 * absf(spread(i, d.count)))
		var tilt: float = pen.rng.randf_range(-0.35, 0.35) * wide
		var top: PackedVector2Array = [Vector2(x - wide * 0.5 + tilt, -up), Vector2(x - wide * 0.1 + tilt, -up * 0.9), Vector2(x + wide * 0.2 + tilt, -up * 1.0), Vector2(x + wide * 0.5 + tilt, -up * 0.72)]
		var face: PackedVector2Array = top.duplicate()
		face.append_array([Vector2(x + wide * 0.55, 0), Vector2(x - wide * 0.5, 0)])
		pen.shape(face, d.color_2)
		var lid: PackedVector2Array = top.duplicate()
		for j: int in range(top.size() - 1, -1, -1):
			lid.append(top[j] + Vector2(pen.rng.randf_range(-0.04, 0.04) * wide, up * pen.rng.randf_range(0.2, 0.34)))
		pen.shape(lid, d.color, false)
		pen.line([top[1].lerp(top[2], 0.5) + Vector2(0, up * 0.3), Vector2(x + tilt * 0.3, -up * 0.3), Vector2(x - wide * 0.1, -up * 0.05)], InkPen.INK, pen.line_w * 0.7, 1.0)
