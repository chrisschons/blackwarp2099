@tool
class_name CoreShapes
extends RefCounted
## Turns closed SVG paths (Illustrator exports: M C S L H V Z, absolute and relative) into the planet
## core tendrils' cross-sections (plans/planet-core.md PC7): radius-by-angle profiles about the
## shape's centroid (SAMPLES rays, the farthest hit each), mean radius 1, turned so the long axis
## (second moment of the outline) points along angle 0, then softened with a small circular blur.
## And the profile maths CoreTendrils uses: sampling, turning, mirroring, flipping, blending.
## A shape that folds back on itself loses its inner dent (the farthest hit wins); fine for now.

const SAMPLES: int = 64
## Points per curve segment when the path is sampled.
const CURVE_STEPS: int = 16


## Every closed path's profile in an SVG file (res:// path), blurred by `blur` samples.
static func bake_file(path: String, blur: int) -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		push_warning("CoreShapes: can't read %s" % path)
		return out
	for poly: PackedVector2Array in svg_paths(f.get_as_text()):
		out.append(baked(poly, blur))
	return out


## A sampled outline's finished profile: profile_of, aligned, blurred, mean 1.
static func baked(poly: PackedVector2Array, blur: int) -> PackedFloat32Array:
	return normalized(blurred(aligned(profile_of(poly)), blur))


# ---------------- reading SVG paths ----------------

## Every <path d="..."> in an SVG's text, each sampled into an outline.
static func svg_paths(text: String) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	var re: RegEx = RegEx.create_from_string("<path[^>]*?\\sd=\"([^\"]*)\"")
	for m: RegExMatch in re.search_all(text):
		var poly: PackedVector2Array = path_points(m.get_string(1))
		if poly.size() >= 3:
			out.append(poly)
	return out


## One path's `d` sampled into points (curves CURVE_STEPS points each). The first subpath only.
static func path_points(d: String) -> PackedVector2Array:
	var re: RegEx = RegEx.create_from_string("[MmCcSsLlHhVvZz]|[-+]?(?:\\d+\\.?\\d*|\\.\\d+)(?:[eE][-+]?\\d+)?")
	var toks: Array[String] = []
	for m: RegExMatch in re.search_all(d):
		toks.append(m.get_string())
	var out: PackedVector2Array = PackedVector2Array()
	var cur: Vector2 = Vector2.ZERO
	var start: Vector2 = Vector2.ZERO
	var last_ctrl: Vector2 = Vector2.ZERO  # second control point of the last curve (for S)
	var cmd: String = ""
	var i: int = 0
	var started: bool = false
	while i < toks.size():
		var tk: String = toks[i]
		if tk.length() == 1 and "MmCcSsLlHhVvZz".contains(tk):
			cmd = tk
			i += 1
			if cmd == "Z" or cmd == "z":
				return out
			continue
		var rel: bool = cmd == cmd.to_lower()
		var base: Vector2 = cur if rel else Vector2.ZERO
		match cmd.to_upper():
			"M":
				if started:
					return out
				cur = base + Vector2(toks[i].to_float(), toks[i + 1].to_float())
				i += 2
				start = cur
				out.append(cur)
				started = true
				last_ctrl = cur
				cmd = "l" if rel else "L"  # (more pairs after M are lines)
			"L":
				cur = base + Vector2(toks[i].to_float(), toks[i + 1].to_float())
				i += 2
				out.append(cur)
				last_ctrl = cur
			"H":
				cur = Vector2((cur.x if rel else 0.0) + toks[i].to_float(), cur.y)
				i += 1
				out.append(cur)
				last_ctrl = cur
			"V":
				cur = Vector2(cur.x, (cur.y if rel else 0.0) + toks[i].to_float())
				i += 1
				out.append(cur)
				last_ctrl = cur
			"C":
				var c1: Vector2 = base + Vector2(toks[i].to_float(), toks[i + 1].to_float())
				var c2: Vector2 = base + Vector2(toks[i + 2].to_float(), toks[i + 3].to_float())
				var e: Vector2 = base + Vector2(toks[i + 4].to_float(), toks[i + 5].to_float())
				i += 6
				_cubic(out, cur, c1, c2, e)
				last_ctrl = c2
				cur = e
			"S":
				var c1s: Vector2 = cur * 2.0 - last_ctrl
				var c2s: Vector2 = base + Vector2(toks[i].to_float(), toks[i + 1].to_float())
				var es: Vector2 = base + Vector2(toks[i + 2].to_float(), toks[i + 3].to_float())
				i += 4
				_cubic(out, cur, c1s, c2s, es)
				last_ctrl = c2s
				cur = es
			_:
				i += 1
	return out


static func _cubic(out: PackedVector2Array, a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> void:
	for k: int in range(1, CURVE_STEPS + 1):
		out.append(a.bezier_interpolate(b, c, d, float(k) / CURVE_STEPS))


# ---------------- outline → profile ----------------

## The polygon's area centroid.
static func centroid(poly: PackedVector2Array) -> Vector2:
	var a: float = 0.0
	var c: Vector2 = Vector2.ZERO
	for i: int in poly.size():
		var p: Vector2 = poly[i]
		var q: Vector2 = poly[(i + 1) % poly.size()]
		var cr: float = p.cross(q)
		a += cr
		c += (p + q) * cr
	if absf(a) < 1e-9:
		var m: Vector2 = Vector2.ZERO
		for p: Vector2 in poly:
			m += p
		return m / maxf(poly.size(), 1)
	return c / (3.0 * a)


## The outline's radius at SAMPLES angles about its centroid (the farthest crossing of each ray).
## Angles run with Godot's y down, as the screen shows it.
static func profile_of(poly: PackedVector2Array) -> PackedFloat32Array:
	var c: Vector2 = centroid(poly)
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(SAMPLES)
	for k: int in SAMPLES:
		var dir: Vector2 = Vector2.from_angle(TAU * k / SAMPLES)
		var far: float = 0.0
		for i: int in poly.size():
			var a: Vector2 = poly[i] - c
			var b: Vector2 = poly[(i + 1) % poly.size()] - c
			var e: Vector2 = b - a
			var den: float = dir.cross(e)
			if absf(den) < 1e-12:
				continue
			var t: float = a.cross(e) / den  # along the ray
			var s: float = a.cross(dir) / den  # along the edge
			if t > 0.0 and s >= 0.0 and s <= 1.0:
				far = maxf(far, t)
		out[k] = far
	return out


# ---------------- profile maths ----------------

## The profile's radius at angle `a` (radians; linear between samples).
static func sample(p: PackedFloat32Array, a: float) -> float:
	var n: int = p.size()
	var f: float = fposmod(a / TAU, 1.0) * n
	var i: int = int(f) % n
	return lerpf(p[i], p[(i + 1) % n], f - floorf(f))


## The shape turned by `rot` (radians).
static func rotated(p: PackedFloat32Array, rot: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(p.size())
	for k: int in p.size():
		out[k] = sample(p, TAU * k / p.size() - rot)
	return out


## Mirrored across its long axis (angle 0).
static func mirrored(p: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(p.size())
	for k: int in p.size():
		out[k] = p[(p.size() - k) % p.size()]
	return out


## Flipped end for end (turned half round).
static func flipped(p: PackedFloat32Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(p.size())
	var h: int = p.size() / 2
	for k: int in p.size():
		out[k] = p[(k + h) % p.size()]
	return out


## The angle of the outline's long axis (second moment of its points).
static func long_axis(p: PackedFloat32Array) -> float:
	var sxx: float = 0.0
	var syy: float = 0.0
	var sxy: float = 0.0
	for k: int in p.size():
		var v: Vector2 = Vector2.from_angle(TAU * k / p.size()) * p[k]
		sxx += v.x * v.x
		syy += v.y * v.y
		sxy += v.x * v.y
	return 0.5 * atan2(2.0 * sxy, sxx - syy)


## Turned so its long axis lies along angle 0.
static func aligned(p: PackedFloat32Array) -> PackedFloat32Array:
	return rotated(p, -long_axis(p))


## A circular Gaussian blur of `k` samples (0: as it is).
static func blurred(p: PackedFloat32Array, k: int) -> PackedFloat32Array:
	if k <= 0:
		return p.duplicate()
	var w: PackedFloat32Array = PackedFloat32Array()
	var sum: float = 0.0
	for j: int in range(-2 * k, 2 * k + 1):
		var x: float = exp(-float(j * j) / (2.0 * k * k))
		w.append(x)
		sum += x
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(p.size())
	for i: int in p.size():
		var acc: float = 0.0
		for j: int in w.size():
			acc += p[posmod(i + j - 2 * k, p.size())] * w[j]
		out[i] = acc / sum
	return out


## Scaled to mean radius 1.
static func normalized(p: PackedFloat32Array) -> PackedFloat32Array:
	var m: float = 0.0
	for x: float in p:
		m += x
	m /= maxf(p.size(), 1)
	var out: PackedFloat32Array = p.duplicate()
	if m > 1e-9:
		for k: int in out.size():
			out[k] /= m
	return out


## Sample by sample between `a` (f 0) and `b` (f 1).
static func blend(a: PackedFloat32Array, b: PackedFloat32Array, f: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(a.size())
	for k: int in a.size():
		out[k] = lerpf(a[k], b[k], f)
	return out


## A plain circle (every sample 1).
static func circle() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(SAMPLES)
	out.fill(1.0)
	return out
