class_name CloudShape
extends RefCounted
## A cloud's outline from its CloudDef and a seed (plans/sky.md SK1), plain and static so the tests
## can check it. Local space: the lowest tier's base runs along y = 0 (up is negative y), centred
## on x = 0. The head is upwind, the tail downwind (`wind_side` 1: the wind blows to +x, so the
## tail is on the right).
##
## The top is value noise sampled every `facet` px and joined by straight segments (faceted, never
## a smooth bubble), under an envelope that rises fast at the head and falls slowly into the tail.

## The envelope's height at the head's top and the tail's start (the body domes up to 1 between).
const SHOULDER: float = 0.72
## The base wobble's reach as a share of the height at flat_base 0 (steps included).
const WOBBLE: float = 0.2


## Every piece of the cloud in draw order (upper tiers first, the lowest, then tail strands):
## { pieces: Array[PackedVector2Array], heights: Array[PackedFloat32Array] (per vertex, share of
## that piece's own height above its base: 0 at the base, 1 at its top), globals: the same as a
## share of the whole cloud's height, bases: Array[float] (each tier's base y; strands: NAN),
## kinds: Array[StringName] (&"tier" / &"strand"), top / base: the lowest tier's top and base
## points, width, height }.
## `opts`: creep (noise offset, in facets: the slow reshaping), tail_k (× the tail share: wind).
static func build(def: CloudDef, seed: int, wind_side: int = 1, opts: Dictionary = {}) -> Dictionary:
	var creep: float = float(opts.get("creep", 0.0))
	var tail_k: float = float(opts.get("tail_k", 1.0))
	var w: float = maxf(def.facet * 2.0, roundf(def.width_for(seed) / def.facet) * def.facet)
	var h: float = w * def.height
	var pieces: Array[PackedVector2Array] = []
	var heights: Array[PackedFloat32Array] = []
	var bases: Array[float] = []
	var kinds: Array[StringName] = []
	var main: Dictionary = slab(def, seed, w, h, 0.0, 0.0, minf(0.85, def.tail * tail_k), creep)
	# Upper tiers sit on the one below, toward the head, each with its own flat base.
	var uppers: Array[Dictionary] = []
	var below_base: float = 0.0
	var below_h: float = h
	var below_w: float = w
	var below_x: float = 0.0
	for k: int in range(1, def.tiers):
		var tw: float = maxf(def.facet * 2.0, roundf(below_w * (0.72 - 0.1 * float(k - 1)) / def.facet) * def.facet)
		var th: float = tw * def.height * 0.95
		var shift: float = (hash01(seed, 40.0 + k) - 0.65) * 2.0 * def.tier_offset * w
		var cx: float = below_x - below_w * 0.5 + tw * 0.5 + below_w * 0.08 + shift
		cx = clampf(cx, -w * 0.5 + tw * 0.5, w * 0.5 - tw * 0.5)
		var by: float = below_base - below_h * 0.55
		uppers.append(slab(def, seed * 31 + k * 977, tw, th, cx, by, minf(0.85, def.tail * 0.6 * tail_k), creep))
		below_base = by
		below_h = th
		below_w = tw
		below_x = cx
	uppers.reverse()
	for s: Dictionary in uppers:
		pieces.append(s.points)
		heights.append(s.heights)
		bases.append(s.base_y)
		kinds.append(&"tier")
	pieces.append(main.points)
	heights.append(main.heights)
	bases.append(0.0)
	kinds.append(&"tier")
	for st: PackedVector2Array in strands(def, seed, main, w, h):
		pieces.append(st)
		var hs: PackedFloat32Array = []
		hs.resize(st.size())
		hs.fill(0.5)
		heights.append(hs)
		bases.append(NAN)
		kinds.append(&"strand")
	# Shares of the whole cloud's height (for the lit top over all tiers).
	var top_y: float = 0.0
	for p: PackedVector2Array in pieces:
		for v: Vector2 in p:
			top_y = minf(top_y, v.y)
	var globals: Array[PackedFloat32Array] = []
	for p: PackedVector2Array in pieces:
		var g: PackedFloat32Array = []
		for v: Vector2 in p:
			g.append(clampf(v.y / minf(top_y, -1.0), 0.0, 1.0))
		globals.append(g)
	var top: PackedVector2Array = main.top
	var base: PackedVector2Array = main.base
	if wind_side < 0:
		for i: int in pieces.size():
			pieces[i] = mirror(pieces[i])
			heights[i] = heights[i].duplicate()
			heights[i].reverse()
			globals[i].reverse()
		top = mirror(top)
		base = mirror(base)
	return { "pieces": pieces, "heights": heights, "globals": globals, "bases": bases, "kinds": kinds,
		"top": top, "base": base, "width": w, "height": h }


## The lowest tier's outline (the base, then the faceted top back across).
static func outline(def: CloudDef, seed: int, wind_side: int = 1) -> PackedVector2Array:
	var b: Dictionary = build(def, seed, wind_side)
	var kinds: Array[StringName] = b.kinds
	return b.pieces[kinds.size() - 1 - kinds.count(&"strand")]


## One slab: width `w`, height `h`, centred on `cx`, base along `by`, its tail `tail` of the
## width. { points (base left to right, then the top right to left), heights, top, base, base_y }.
static func slab(def: CloudDef, seed: int, w: float, h: float, cx: float, by: float, tail: float,
		creep: float) -> Dictionary:
	var x0: float = cx - w * 0.5
	var n: int = roundi(w / def.facet)
	var hl: float = lerpf(0.3, 0.06, def.head)  # the head's share of the width
	var u0: float = 1.0 - tail
	var top: PackedVector2Array = []
	var tops: PackedFloat32Array = []
	for i: int in n + 1:
		var u: float = float(i) / float(n)
		var x: float = x0 + float(i) * def.facet
		var lump: float = 1.0 - def.lumps * 0.6 + def.lumps * 1.2 * noise2(seed, float(i) / 2.2 + creep, float(i) * 0.85 + creep * 1.7)
		var th: float = h * envelope(u, hl, u0, def.head) * lump
		if i == n:
			th = maxf(def.tail_thin, 0.5)
		th = maxf(th, maxf(def.tail_thin, 0.5))
		var b: float = by + base_wobble(def, seed, h, (x - x0) / w)
		top.append(Vector2(x, b - th))
		tops.append(th)
	# The base, at the same x as the top (so the two never cross).
	var base: PackedVector2Array = []
	for i: int in n + 1:
		var x: float = x0 + float(i) * def.facet
		base.append(Vector2(x, by + base_wobble(def, seed, h, (x - x0) / w)))
	var pts: PackedVector2Array = base.duplicate()
	var hs: PackedFloat32Array = []
	for v: Vector2 in base:
		hs.append(0.0)
	for i: int in range(n, -1, -1):
		pts.append(top[i])
		hs.append(clampf((by - top[i].y) / h, 0.0, 1.0))
	return { "points": pts, "heights": hs, "top": top, "base": base, "base_y": by, "tops": tops }


## The envelope over the width (u 0 at the head, 1 at the tail's end): blunt at the head, flat
## body, a long fall into the tail.
static func envelope(u: float, hl: float, u0: float, head: float) -> float:
	if u < hl:
		return lerpf(head * 0.6, SHOULDER, sqrt(u / maxf(hl, 0.001)))
	if u <= u0:
		var x: float = (u - hl) / maxf(u0 - hl, 0.001) * 2.0 - 1.0
		return SHOULDER + (1.0 - SHOULDER) * (1.0 - x * x)
	var k: float = (u - u0) / maxf(1.0 - u0, 0.001)
	return SHOULDER * pow(1.0 - k, 1.6)


## The base's offset from flat at share `u` of the width: a slow wobble and the odd step, both
## scaled by (1 − flat_base). Within ±WOBBLE × height × (1 − flat_base).
static func base_wobble(def: CloudDef, seed: int, h: float, u: float) -> float:
	var rough: float = 1.0 - def.flat_base
	if rough <= 0.0:
		return 0.0
	var wob: float = (value_noise(seed + 11, u * 3.0) - 0.5) * 2.0 * 0.6
	var step_at: float = hash01(seed, 7.0)
	var step: float = (0.4 if u > step_at else 0.0) * (1.0 if hash01(seed, 8.0) < rough else 0.0)
	return clampf(wob + step - 0.2, -1.0, 1.0) * WOBBLE * h * rough


## Tail strands: thin wedges leaving the main tail and running on past it to a point.
static func strands(def: CloudDef, seed: int, main: Dictionary, w: float, h: float) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if def.strands <= 1 or def.tail <= 0.0:
		return out
	var top: PackedVector2Array = main.top
	var n: int = top.size() - 1
	for s: int in range(1, def.strands):
		var u: float = 1.0 - def.tail * (0.75 - 0.2 * float(s))
		var i: int = clampi(roundi(u * float(n)), 1, n - 1)
		var at: Vector2 = top[i]
		var thick: float = maxf(def.tail_thin * 2.0, (main.tops as PackedFloat32Array)[i] * 0.45)
		var reach: float = w * def.tail * (0.35 + 0.3 * hash01(seed, 60.0 + s))
		var lift: float = h * (0.12 + 0.12 * float(s)) * (1.0 if s % 2 == 1 else 0.4)
		var end: Vector2 = Vector2(at.x + reach, at.y - lift)
		var mid: Vector2 = at.lerp(end, 0.5) + Vector2(0, -lift * 0.15)
		out.append(PackedVector2Array([
			Vector2(at.x - def.facet * 0.5, at.y + thick * 0.6), at + Vector2(0, -thick * 0.2),
			mid + Vector2(0, -thick * 0.3), end, mid + Vector2(0, thick * 0.25)]))
	return out


static func mirror(p: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in range(p.size() - 1, -1, -1):
		out.append(Vector2(-p[i].x, p[i].y))
	return out


## The y of polyline `line` (sorted by x either way) at `x` (linear between points).
static func y_on(line: PackedVector2Array, x: float) -> float:
	var pts: Array = Array(line)
	pts.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	if x <= pts[0].x:
		return pts[0].y
	for i: int in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		if x <= b.x:
			return lerpf(a.y, b.y, (x - a.x) / maxf(b.x - a.x, 0.0001))
	return pts[pts.size() - 1].y


## Outward unit normals of each edge (i → i + 1) of a closed polygon, either winding.
static func normals(p: PackedVector2Array) -> PackedVector2Array:
	var area: float = 0.0
	for i: int in p.size():
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % p.size()]
		area += a.x * b.y - b.x * a.y
	var out: PackedVector2Array = []
	for i: int in p.size():
		var e: Vector2 = p[(i + 1) % p.size()] - p[i]
		var nrm: Vector2 = Vector2(e.y, -e.x).normalized()
		out.append(-nrm if area < 0.0 else nrm)
	return out


# ---------------- noise ----------------

## A repeatable 0..1 from a seed and a number.
static func hash01(seed: int, x: float) -> float:
	return float(hash(Vector2(float(seed), x)) & 0xFFFFFF) / 16777215.0


## 1D value noise, 0..1, smooth between whole numbers.
static func value_noise(seed: int, x: float) -> float:
	var i: float = floorf(x)
	var f: float = x - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(hash01(seed, i), hash01(seed, i + 1.0), f)


## Two octaves (coarse, fine), 0..1.
static func noise2(seed: int, a: float, b: float) -> float:
	return value_noise(seed, a) * 0.65 + value_noise(seed + 101, b) * 0.35
