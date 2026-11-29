@tool
class_name CoreTendrils
extends RefCounted
## The tendrils' maths (plans/planet-core.md PC6–PC9), kept static so it can be tested: making them
## from a seed, the local root shape and how it's strung from the globe to the crossing, the rings
## along a tendril (depth, radius, cross-section), the plane, crossings. CoreField draws them.
##
## A tendril is a dictionary: at (where it crosses the play layer, world px; for one that stays
## behind, the world point its end is above), r (radius at the plane), behind, end (its end depth
## behind the plane; 0 for crossing ones), root (its root depth), local (the root shape, from 0 to
## its end E, heading +x), root_off (where on the globe it starts, unit disc), hue, front_len (world
## px past the plane, 0 for behind ones), front_depth, front_turns (heading offsets every
## front_step px), and its rings (fill_rings).

## The cross-sections' radii are bounded by this × the radius (for quick rejects).
const PROFILE_MAX: float = 2.6


# ---------------- making them ----------------

## The tendrils the seed gives in an area `size` big. Crossings are kept `crossing_gap` apart round
## the loop: a tendril is tried again a few times, then kept behind the plane.
static func make(seed: int, def: TendrilDef, size: Vector2) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "tendrils"])
	var out: Array[Dictionary] = []
	var taken: Array[Dictionary] = []
	for i: int in def.count:
		var behind: bool = rng.randf() < def.behind_share
		var t: Dictionary = {}
		for attempt: int in 8:
			t = _one(rng, def, size, behind or attempt == 7)
			if t.behind or _fits(t, taken, def, size):
				break
		if not t.behind:
			taken.append(t)
		out.append(t)
	return out


static func _one(rng: RandomNumberGenerator, def: TendrilDef, size: Vector2, behind: bool) -> Dictionary:
	var t: Dictionary = {
		"at": Vector2(rng.randf() * size.x, rng.randf() * size.y),
		"r": rng.randf_range(def.radius.x, def.radius.y),
		"behind": behind,
		"end": rng.randf_range(def.behind_depth.x, def.behind_depth.y) if behind else 0.0,
		"root": def.root_depth * (1.0 + rng.randf_range(-def.root_spread, def.root_spread)),
		"root_off": Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()),
		"hue": rng.randf(),
		"front_depth": rng.randf_range(def.front_depth.x, def.front_depth.y),
		"seed": rng.randi(),
	}
	var keys: int = 0 if behind else rng.randi_range(def.front_keys.x, maxi(def.front_keys.x, def.front_keys.y))
	t.front_keys = keys
	t.front_len = keys * def.key_len
	var lr: RandomNumberGenerator = RandomNumberGenerator.new()
	lr.seed = int(t.seed)
	t.local = grow_local(lr, def)
	# The front's heading wander, as offsets from its start heading every front_step px.
	var turns: PackedFloat32Array = PackedFloat32Array([0.0])
	var turn: float = 0.0
	var h: float = 0.0
	for j: int in int(ceilf(float(t.front_len) / def.front_step)) + 1:
		turn = turn * def.front_persist + lr.randfn(0.0, def.front_wander)
		h += turn
		h -= h * def.front_straighten
		turns.append(h)
	t.front_turns = turns
	t.swell_noise = noise_values(lr, 64)
	t.kick_sign = 1.0 if lr.randf() < 0.5 else -1.0
	t.sway_ph = Vector4(lr.randf() * TAU, lr.randf() * TAU, lr.randf() * TAU, lr.randf() * TAU)
	return t


static func _fits(t: Dictionary, taken: Array[Dictionary], def: TendrilDef, size: Vector2) -> bool:
	for o: Dictionary in taken:
		if gap_between(t, o, size) < def.crossing_gap:
			return false
	return true


## The space between two crossings round the loop (edge to edge, each taken as a circle as big as
## its shape can reach: on the safe side).
static func gap_between(a: Dictionary, b: Dictionary, size: Vector2) -> float:
	var pb: Vector2 = Area.nearest_copy(b.at, a.at, size)
	return (a.at as Vector2).distance_to(pb) - crossing_reach(a.r) - crossing_reach(b.r)


## How far a crossing's shape can reach from its middle (radius × the widest shape, a little swell).
static func crossing_reach(r: float) -> float:
	return r * 1.6


# ---------------- the root shape (PC6) ----------------

## A kinked path heading roughly +x in unit steps (strung.grow_local in the prototype), rounded with
## two passes of corner cutting. Starts at (0, 0).
static func grow_local(rng: RandomNumberGenerator, def: TendrilDef) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
	var xy: Vector2 = Vector2.ZERO
	var h: float = rng.randfn(0.0, 0.3)
	var turn: float = 0.0
	for i: int in def.steps:
		var t: float = float(i) / def.steps
		turn = turn * def.persist + rng.randfn(0.0, def.wander * (1.0 + def.wander_grow * t))
		if rng.randf() < def.kink_chance * (0.5 + t):
			turn += (1.0 if rng.randf() < 0.5 else -1.0) * rng.randf_range(def.kink.x, def.kink.y)
		h += turn
		h -= wrapf(h, -PI, PI) * def.straighten
		xy += Vector2.from_angle(h)
		pts.append(xy)
	for pass_i: int in 2:
		pts = chaikin(pts)
	return pts


## One pass of corner cutting (keeps both ends).
static func chaikin(pts: PackedVector2Array) -> PackedVector2Array:
	var q: PackedVector2Array = PackedVector2Array([pts[0]])
	for i: int in pts.size() - 1:
		q.append(pts[i].lerp(pts[i + 1], 0.25))
		q.append(pts[i].lerp(pts[i + 1], 0.75))
	q.append(pts[pts.size() - 1])
	return q


## Arc length along a path, normalised to 0–1.
static func arc_fractions(pts: PackedVector2Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array([0.0])
	var acc: float = 0.0
	for i: int in range(1, pts.size()):
		acc += pts[i].distance_to(pts[i - 1])
		out.append(acc)
	for i: int in out.size():
		out[i] = out[i] / maxf(acc, 1e-6)
	return out


## The point at arc fraction `u` along a path (with its fractions).
static func point_at(pts: PackedVector2Array, us: PackedFloat32Array, u: float) -> Vector2:
	var i: int = clampi(us.bsearch(u), 1, us.size() - 1)
	var f: float = inverse_lerp(us[i - 1], us[i], u) if us[i] > us[i - 1] else 0.0
	return pts[i - 1].lerp(pts[i], clampf(f, 0.0, 1.0))


## The similarity (turn and scale, no skew) taking the local shape's start (0, 0) to `a` and its end
## `e` to `c`.
static func strung(e: Vector2, a: Vector2, c: Vector2) -> Transform2D:
	var rot: float = (c - a).angle() - e.angle()
	var sc: float = a.distance_to(c) / maxf(e.length(), 1e-6)
	return Transform2D(rot, Vector2(sc, sc), 0.0, a)


## A ring's depth behind the plane at fraction `u` from the root (deep fast, easing into `end`).
static func depth_behind(u: float, root: float, end: float, power: float) -> float:
	return end + (root - end) * pow(clampf(1.0 - u, 0.0, 1.0), power)


## How far past the plane a ring is in the look (0 calm and see-through, 1 bold and varied).
static func plane_factor(depth: float, def: TendrilDef) -> float:
	return smoothstep(def.plane_from, def.plane_to, depth)


## Values for smooth 1D noise (noise1).
static func noise_values(rng: RandomNumberGenerator, n: int) -> PackedFloat32Array:
	var v: PackedFloat32Array = PackedFloat32Array()
	for i: int in n:
		v.append(rng.randf_range(-1.0, 1.0))
	return v


## Smooth 1D value noise (−1 to 1).
static func noise1(v: PackedFloat32Array, x: float) -> float:
	var i: int = floori(x)
	var f: float = x - i
	f = f * f * (3.0 - 2.0 * f)
	return lerpf(v[posmod(i, v.size())], v[posmod(i + 1, v.size())], f)


# ---------------- rings ----------------

## The tendril's rings, laid out once: behind the plane from the root (u 0) to the crossing (u 1),
## then past it every few world px to the end. Each: part (0 behind, 1 front), u (behind: fraction;
## front: world px past the plane), depth, base radius (world px before the depth scale), s (px
## along at nominal_reach, for the pulse), tear (0–1: the tear at the tip, tear_at), ring_local (behind: the point on the local shape), profiles (the cross-section in its own frame,
## twist included) and pmax (its biggest radius). cross: the ring at the plane (behind ones: the
## last).
static func fill_rings(t: Dictionary, def: TendrilDef, view: float = 810.0) -> void:
	var part: PackedByteArray = PackedByteArray()
	var us: PackedFloat32Array = PackedFloat32Array()
	var depth: PackedFloat32Array = PackedFloat32Array()
	var rad: PackedFloat32Array = PackedFloat32Array()
	var ss: PackedFloat32Array = PackedFloat32Array()
	var tear: PackedFloat32Array = PackedFloat32Array()
	var local: PackedVector2Array = t.local
	var lus: PackedFloat32Array = arc_fractions(local)
	var lp: PackedVector2Array = PackedVector2Array()
	var reach: float = def.nominal_reach
	var r: float = t.r
	var noise: PackedFloat32Array = t.swell_noise
	var u: float = 0.0
	while true:
		var d: float = depth_behind(u, t.root, t.end, def.depth_power)
		var s: float = u * reach
		var rr: float = r * (def.taper + (1.0 - def.taper) * pow(u, 0.9)) * (1.0 + def.swell * noise1(noise, s / def.swell_period))
		part.append(0)
		us.append(u)
		depth.append(d)
		rad.append(rr)
		ss.append(s)
		tear.append(0.0)
		lp.append(point_at(local, lus, u))
		if u >= 1.0:
			break
		var rs: float = rr * CoreField.scale_at(d, view)
		u = minf(1.0, u + maxf(def.min_spacing, def.ring_spacing * rs) / reach)
	t.cross = us.size() - 1
	var fl: float = t.front_len
	if fl > 0.0:
		var w: float = 0.0
		while w < fl:
			var rr0: float = r * (1.0 + def.front_grow * w / fl)
			var k: float = CoreField.scale_at(t.front_depth * w / fl, view)
			w = minf(fl, w + maxf(def.min_spacing / k, def.ring_spacing * rr0))
			var s: float = reach + w
			part.append(1)
			us.append(w)
			depth.append(t.front_depth * w / fl)
			rad.append(r * (1.0 + def.front_grow * w / fl) * (1.0 + def.swell * noise1(noise, s / def.swell_period)))
			ss.append(s)
			tear.append(tear_at(w, fl, def))
			lp.append(Vector2.ZERO)
	t.part = part
	t.u = us
	t.depth = depth
	t.base_r = rad
	t.s = ss
	t.tear = tear
	t.ring_local = lp
	var keys: Array = key_runs(t, def)
	var profiles: Array[PackedFloat32Array] = []
	var pmax: PackedFloat32Array = PackedFloat32Array()
	for i: int in us.size():
		var pr: PackedFloat32Array = profile_at(keys[0], keys[1], ss[i] / def.key_len, plane_factor(depth[i], def))
		profiles.append(pr)
		var m: float = 0.0
		for x: float in pr:
			m = maxf(m, x)
		pmax.append(m)
	t.profiles = profiles
	t.pmax = pmax


## The tendril's two runs of shape keys [calm, varied]: each key { p (the shape, mirrored and/or
## flipped), twist }. Circles when there are no shapes.
static func key_runs(t: Dictionary, def: TendrilDef) -> Array:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([int(t.seed), "keys"])
	var n: int = int(ceilf((def.nominal_reach + float(t.front_len)) / def.key_len)) + 3
	var calm: Array[PackedFloat32Array] = []
	var varied: Array[PackedFloat32Array] = []
	if def.shapes != null:
		calm = def.shapes.calm
		varied = def.shapes.varied
	return [_run(rng, calm, n, def.twist), _run(rng, varied if not varied.is_empty() else calm, n, def.twist)]


static func _run(rng: RandomNumberGenerator, pool: Array[PackedFloat32Array], n: int, twist: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in n:
		var p: PackedFloat32Array = CoreShapes.circle()
		if not pool.is_empty():
			p = pool[rng.randi() % pool.size()]
			if rng.randf() < 0.5:
				p = CoreShapes.mirrored(p)
			if rng.randf() < 0.5:
				p = CoreShapes.flipped(p)
		out.append({ "p": p, "twist": rng.randf_range(-twist, twist) })
	return out


## The cross-section at key coordinate `kf` (keys blend with smoothstep in their aligned frame, the
## twist as an angle) with the calm run blended into the varied one by `front` (the plane factor).
static func profile_at(calm: Array[Dictionary], varied: Array[Dictionary], kf: float, front: float) -> PackedFloat32Array:
	var a: PackedFloat32Array = keyed(calm, kf) if front < 0.999 else PackedFloat32Array()
	var b: PackedFloat32Array = keyed(varied, kf) if front > 0.001 else PackedFloat32Array()
	if b.is_empty():
		return a
	if a.is_empty():
		return b
	return CoreShapes.blend(a, b, front)


## One run's shape at key coordinate `kf`.
static func keyed(run: Array[Dictionary], kf: float) -> PackedFloat32Array:
	var k0: int = clampi(floori(kf), 0, run.size() - 2)
	var f: float = smoothstep(0.0, 1.0, clampf(kf - k0, 0.0, 1.0))
	var a: Dictionary = run[k0]
	var b: Dictionary = run[k0 + 1]
	return CoreShapes.rotated(CoreShapes.blend(a.p, b.p, f), lerpf(a.twist, b.twist, f))


# ---------------- per frame ----------------

## Headings along a polyline (radians), each from the points `span` px of arc before and after it.
static func headings(pts: PackedVector2Array, span: float) -> PackedFloat32Array:
	var n: int = pts.size()
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(n)
	if n < 2:
		return out
	var cum: PackedFloat32Array = PackedFloat32Array([0.0])
	for i: int in range(1, n):
		cum.append(cum[i - 1] + pts[i].distance_to(pts[i - 1]))
	var lo: int = 0
	var hi: int = 0
	for i: int in n:
		while lo < i and cum[i] - cum[lo + 1] >= span:
			lo += 1
		while hi < n - 1 and cum[hi] - cum[i] < span:
			hi += 1
		var d: Vector2 = pts[hi] - pts[lo]
		out[i] = d.angle() if d.length_squared() > 1e-12 else (out[i - 1] if i > 0 else 0.0)
	return out


## How open the tear is `w` px along a front `fl` long (PC8): it lives in the last step, opening
## over its last tear_length share to full at the tip (a teardrop on the summit).
static func tear_at(w: float, fl: float, def: TendrilDef) -> float:
	return smoothstep(fl - def.key_len * def.tear_length, fl, w)


## One ring's dome at `p` (the shader's ring_dome, for tests): its height there (base `h` + radius
## in screen px × dome × √(1 − q²), q the distance over the shape's radius that way), or -INF
## outside it.
static func dome_at(p: Vector2, c: Vector2, r: float, prof: PackedFloat32Array, rot: float, h: float, px: float, dome: float) -> float:
	var d: Vector2 = p - c
	var rb: float = r * CoreShapes.sample(prof, d.angle() - rot)
	var q: float = d.length() / maxf(rb, 1e-4)
	if q >= 1.0:
		return -INF
	return h + r / px * dome * sqrt(1.0 - q * q)


## A crossing's solid: the cross-section `prof` (turned by `rot`) at radius `r` round `c`, `n` points.
static func crossing_polygon(c: Vector2, r: float, prof: PackedFloat32Array, rot: float, n: int) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in n:
		var a: float = TAU * k / n
		out.append(c + Vector2.from_angle(a) * r * CoreShapes.sample(prof, a - rot))
	return out


## The pulse's strength at `s` px along a tendril at time `t`, `since` seconds after the last big
## pulse started (PC9): the regular waves plus the big one × big_strength.
static func wave(pulse: PulseDef, s: float, t: float, since: float) -> float:
	return pulse.bump(s, t) + pulse.big_bump(s, since) * pulse.big_strength


## The most a pulse may swell a ring at `depth` (radius ×): max_crossing_swell at the play layer,
## loosening over swell_ease px either side, so a pulse can't trap the player.
static func swell_cap(pulse: PulseDef, depth: float, swell_ease: float = 400.0) -> float:
	return 1.0 + pulse.max_crossing_swell + absf(depth) / swell_ease * pulse.swell * (1.0 + pulse.big_strength)


## How much a root sways and kicks at `u` (0 at the globe, 1 at the crossing): both ends stay put.
static func sway_weight(u: float) -> float:
	return sin(PI * clampf(u, 0.0, 1.0))


## A tendril's visibility by where its crossing's copy is from the camera (`rel`, world px) in an
## area `size` big: 1 up to fade.x of the size, 0 from fade.y on (the farther axis counts).
static func loop_alpha(rel: Vector2, size: Vector2, fade: Vector2) -> float:
	var f: float = maxf(absf(rel.x) / maxf(size.x, 1.0), absf(rel.y) / maxf(size.y, 1.0))
	return 1.0 - smoothstep(fade.x, fade.y, f)


## How far the root end has melted into the globe (1 none, 0 gone): from root_fade of the root
## depth on.
static func root_alpha(depth: float, root_depth: float, root_fade: float) -> float:
	if depth >= 0.0:
		return 1.0
	return 1.0 - smoothstep(root_fade, 1.0, depth / minf(root_depth, -1.0))
