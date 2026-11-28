@tool
class_name CoreTendrils
extends RefCounted
## The tendrils' maths (plans/planet-core.md PC2), kept static so it can be tested: making them from
## a seed, the curve through their control points, the rings along it, and how a ring looks once
## projected. CoreField draws them.
##
## A tendril's points are Vector3s: x, y (world px) and depth (as a layer's name). Lengths and
## tangents count depth in world px the way the projection sees it (depth_world()).

## World px per unit of depth for lengths and tangents: a decor layer's z (depth / 50 × parallax)
## at 2.7 world px per z (the camera distance D is view / 2.7 z, so the view height is about D).
static func depth_world() -> float:
	var par: float = CoreField.EDITOR_PARALLAX if Engine.is_editor_hint() else Tune.parallax
	return par * DepthLayer.VIEW_PER_Z / DepthLayer.DEPTH_PER_Z


## A point with its depth turned into world px (for lengths and directions).
static func flat(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y, p.z * depth_world())


# ---------------- making them ----------------

## The tendrils the seed gives in an area `size` big: each { ctrl (PackedVector3Array, root first,
## with a phantom point at each end for the curve), knob (bool), parent (-1, or the tendril a lump
## grows from), r_root, r_front (radius at root and front end), hue (its start along the palette),
## lumps (Array of indices), and its rings (fill_rings): u, s, length, r, pts }. Lumps follow their
## tendril in the list. Where they cross the play layer (crossings_of) they're kept
## `crossing_gap` apart round the loop and not too stretched: a tendril is tried again a few times,
## then pushed behind the play layer.
static func make(seed: int, def: TendrilDef, size: Vector2) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "tendrils"])
	var out: Array[Dictionary] = []
	var taken: Array[Dictionary] = []  # crossings so far
	for i: int in def.count:
		var group: Array[Dictionary] = []
		for attempt: int in 8:
			group = _one(rng, def, size, attempt == 7)
			var cs: Array[Dictionary] = []
			for t: Dictionary in group:
				cs.append_array(crossings_of(t, def))
			if attempt == 7 or _fits(cs, taken, def, size):
				taken.append_array(cs)
				break
		var me: int = out.size()
		for k: int in group.size():
			var t: Dictionary = group[k]
			if k > 0:
				t.parent = me
				(group[0].lumps as Array).append(me + k)
			out.append(t)
	return out


## One tendril and its lumps (`behind`: a knob that stays behind the play layer, no lumps).
static func _one(rng: RandomNumberGenerator, def: TendrilDef, size: Vector2, behind: bool) -> Array[Dictionary]:
	var root: Vector3 = Vector3(rng.randf() * size.x, rng.randf() * size.y,
		def.root_depth * (1.0 + rng.randf_range(-def.root_spread, def.root_spread)))
	var knob: bool = behind or rng.randf() < def.knob_share
	var end_depth: float = def.front_depth
	if behind:
		end_depth = rng.randf_range(-700.0, -350.0)
	elif knob:
		end_depth = rng.randf_range(-600.0, -150.0) if rng.randf() < def.behind_share else rng.randf_range(80.0, 700.0)
	var dir: Vector2 = Vector2.from_angle(rng.randf() * TAU)
	var reach: float = rng.randf_range(def.reach.x, def.reach.y)
	var side: Vector2 = dir.orthogonal()
	var ctrl: PackedVector3Array = PackedVector3Array()
	var n: int = 5
	var bend_a: float = rng.randf_range(-1.0, 1.0) * def.curl
	var bend_b: float = rng.randf_range(-1.0, 1.0) * def.curl
	for k: int in n:
		var t: float = float(k) / float(n - 1)
		# Along: reaches out across the area; depth: comes forward fastest near the end, so the tube
		# spends its length near the play layer (where it reads best).
		var xy: Vector2 = Vector2(root.x, root.y) + dir * reach * t
		xy += side * (sin(t * PI) * bend_a + sin(t * TAU) * bend_b * 0.5)
		var d: float = lerpf(root.z, end_depth, 1.0 - pow(1.0 - t, 1.6))
		ctrl.append(Vector3(xy.x, xy.y, d))
	var r_front: float = rng.randf_range(def.radius.x, def.radius.y)
	var hue: float = rng.randf()
	var main: Dictionary = { "ctrl": with_phantoms(ctrl), "knob": knob, "parent": -1, "r_root": r_front * def.taper,
		"r_front": r_front, "hue": hue, "lumps": [] }
	fill_rings(main, def)
	var group: Array[Dictionary] = [main]
	if knob and not behind:
		var nl: int = rng.randi_range(def.lumps.x, def.lumps.y)
		var tip: Vector3 = ctrl[n - 1]
		var back: Vector3 = (flat(ctrl[n - 1]) - flat(ctrl[n - 2])).normalized()
		var knob_r: float = r_front * def.knob_swell
		for l: int in nl:
			# Out of the knob's front, splayed: a short tube with its own rings and cap.
			var a: Vector3 = (back + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6))).normalized()
			var len: float = knob_r * def.lump_length * rng.randf_range(0.7, 1.2)
			var to: Vector3 = unflat(flat(tip) + a * len)
			var mid: Vector3 = unflat(flat(tip).lerp(flat(to), 0.5) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * len * 0.25)
			var lr: float = knob_r * def.lump_radius
			var lump: Dictionary = { "ctrl": with_phantoms(PackedVector3Array([tip, mid, to])), "knob": true, "parent": 0,
				"r_root": lr, "r_front": lr * 0.85, "hue": hue, "lumps": [] }
			fill_rings(lump, def)
			group.append(lump)
	return group


## A point with its depth back from world px.
static func unflat(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y, p.z / depth_world())


## Works out a tendril's rings: u (curve parameters), s (distance from the root), length, r (radius
## per ring: root to front, a main tendril's knob fattening at the end), pts (ring centres).
static func fill_rings(t: Dictionary, def: TendrilDef) -> void:
	var rp: Dictionary = ring_params(t.ctrl, def.ring_spacing)
	var us: PackedFloat32Array = rp.u
	var ss: PackedFloat32Array = rp.s
	var n: int = us.size()
	var rs: PackedFloat32Array = PackedFloat32Array()
	var pts: PackedVector3Array = PackedVector3Array()
	rs.resize(n)
	pts.resize(n)
	for i: int in n:
		rs[i] = lerpf(t.r_root, t.r_front, ss[i] / maxf(1.0, float(rp.length)))
		pts[i] = curve_at(t.ctrl, us[i])
	if t.knob and t.parent < 0 and n > 1:
		rs[n - 1] *= def.knob_swell
		rs[n - 2] = lerpf(rs[n - 2], rs[n - 1], 0.5)
	t.u = us
	t.s = ss
	t.length = rp.length
	t.r = rs
	t.pts = pts


## Whether new crossings `cs` keep `crossing_gap` from the ones already `taken` (and each other)
## round the loop, and none is stretched past max_crossing_stretch.
static func _fits(cs: Array[Dictionary], taken: Array[Dictionary], def: TendrilDef, size: Vector2) -> bool:
	for k: int in cs.size():
		var c: Dictionary = cs[k]
		if float(c.half_long) > float(c.r) * def.max_crossing_stretch:
			return false
		for o: Dictionary in taken:
			if gap_between(c, o, size) < def.crossing_gap:
				return false
		for j: int in range(k + 1, cs.size()):
			if gap_between(c, cs[j], size) < def.crossing_gap:
				return false
	return true


## How much of a ring at `depth` is drawn toward the globe (0 at the play layer and in front, 1 at
## the root depth).
static func pull_at(depth: float, root_depth: float, pull: float, power: float) -> float:
	if depth >= 0.0:
		return 0.0
	return pull * pow(clampf(depth / minf(root_depth, -1.0), 0.0, 1.0), power)


## A tendril's visibility by where its anchor's copy is from the camera (`rel`, world px) in an area
## `size` big: 1 up to fade.x of the size, 0 from fade.y on (the farther axis counts).
static func loop_alpha(rel: Vector2, size: Vector2, fade: Vector2) -> float:
	var f: float = maxf(absf(rel.x) / maxf(size.x, 1.0), absf(rel.y) / maxf(size.y, 1.0))
	return 1.0 - smoothstep(fade.x, fade.y, f)


## The space between two crossings round the loop (edge to edge, each taken as a circle as big as
## its long axis: on the safe side).
static func gap_between(a: Dictionary, b: Dictionary, size: Vector2) -> float:
	var pb: Vector2 = Area.nearest_copy(b.at, a.at, size)
	return (a.at as Vector2).distance_to(pb) - minf(a.half_long, a.cap) - minf(b.half_long, b.cap)


# ---------------- crossings (PC3) ----------------

## Where a tendril passes through the play layer (depth 0): each { at (world xy), r (the tube's
## radius there), dir (unit, the tube's heading across the play layer), half_long (half the cut's
## long axis: r / how much the tube points along depth), cap (max_crossing_length / 2), ring (the
## ring before the crossing), f (how far to the next) }. `swell`: the radius × this per ring
## (the pulse, PC4; empty: none).
static func crossings_of(t: Dictionary, def: TendrilDef, swell: PackedFloat32Array = PackedFloat32Array()) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var pts: PackedVector3Array = t.pts
	var rs: PackedFloat32Array = t.r
	var dw: float = depth_world()
	for i: int in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		if (a.z < 0.0) == (b.z < 0.0):
			continue
		var f: float = -a.z / (b.z - a.z)
		var at: Vector2 = Vector2(lerpf(a.x, b.x, f), lerpf(a.y, b.y, f))
		var r: float = lerpf(rs[i], rs[i + 1], f)
		if not swell.is_empty():
			r *= lerpf(swell[i], swell[i + 1], f)
		var tan3: Vector3 = Vector3(b.x - a.x, b.y - a.y, (b.z - a.z) * dw)
		var flat_len: float = Vector2(tan3.x, tan3.y).length()
		var dir: Vector2 = Vector2(tan3.x, tan3.y) / flat_len if flat_len > 0.0001 else Vector2.RIGHT
		var along: float = absf(tan3.z) / maxf(tan3.length(), 0.0001)  # (1: straight through)
		out.append({ "at": at, "r": r, "dir": dir, "half_long": r if def.circles else r / maxf(along, 0.05),
			"cap": def.max_crossing_length * 0.5, "ring": i, "f": f })
	return out


## A crossing's shape as a polygon: the cut ellipse (`r` across the tube, half_long along it,
## capped), `n` points.
static func crossing_polygon(c: Dictionary, n: int) -> PackedVector2Array:
	var long: float = minf(c.half_long, c.cap)
	var dir: Vector2 = c.dir
	var across: Vector2 = dir.orthogonal()
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in n:
		var a: float = TAU * float(k) / n
		out.append((c.at as Vector2) + dir * cos(a) * long + across * sin(a) * float(c.r))
	return out


## The control points with a phantom point added at each end (mirrored), so the curve runs through
## all the real ones.
static func with_phantoms(ctrl: PackedVector3Array) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	out.append(ctrl[0] * 2.0 - ctrl[1])
	out.append_array(ctrl)
	out.append(ctrl[ctrl.size() - 1] * 2.0 - ctrl[ctrl.size() - 2])
	return out


## The curve at `u` (0 to the number of real segments): Catmull-Rom through the real points.
static func curve_at(ctrl: PackedVector3Array, u: float) -> Vector3:
	var segs: int = ctrl.size() - 3
	var i: int = clampi(int(floorf(u)), 0, segs - 1)
	var t: float = clampf(u - i, 0.0, 1.0)
	return ctrl[i + 1].cubic_interpolate(ctrl[i + 2], ctrl[i], ctrl[i + 3], t)


## Where the rings go along a tendril: { u (curve parameters), s (distance from the root, world
## px), length } at even spacing.
static func ring_params(ctrl: PackedVector3Array, spacing: float) -> Dictionary:
	var segs: int = ctrl.size() - 3
	var steps: int = segs * 24
	var us: PackedFloat32Array = PackedFloat32Array([0.0])
	var ss: PackedFloat32Array = PackedFloat32Array([0.0])
	var total: float = 0.0
	var next: float = spacing
	var prev: Vector3 = flat(curve_at(ctrl, 0.0))
	for k: int in range(1, steps + 1):
		var u: float = float(k) / 24.0
		var p: Vector3 = flat(curve_at(ctrl, u))
		var step: float = prev.distance_to(p)
		while total + step >= next and step > 0.0:
			var f: float = (next - total) / step
			us.append(u - (1.0 - f) / 24.0)
			ss.append(next)
			next += spacing
		total += step
		prev = p
	if total - ss[ss.size() - 1] > spacing * 0.3:  # the end gets a ring of its own
		us.append(float(segs))
		ss.append(total)
	return { "u": us, "s": ss, "length": total }


## The anchor that picks a tendril's copy round the loop: where it's nearest the play layer.
## (Picking by the root would pop the big front part across the screen when the copy changes.)
static func anchor_of(ctrl: PackedVector3Array) -> Vector2:
	var best: Vector3 = ctrl[1]
	var segs: int = ctrl.size() - 3
	for k: int in segs * 8 + 1:
		var p: Vector3 = curve_at(ctrl, float(k) / 8.0)
		if absf(p.z) < absf(best.z):
			best = p
	return Vector2(best.x, best.y)


# ---------------- how a ring looks ----------------

## A ring of radius `r` around a tube heading along `tangent` (flat: depth in world px), as seen:
## Vector2(long axis, short axis). Pointing straight at the camera, a circle; lying across the
## view, a line.
static func ring_axes(tangent: Vector3, r: float) -> Vector2:
	var l: float = tangent.length()
	if l <= 0.0:
		return Vector2(r, r)
	return Vector2(r, r * absf(tangent.z) / l)


## Points round an ellipse at `c` with axes `axes` (long across `dir`, short along it), from angle
## a0 to a1 in `n` steps. `dir` must be a unit vector.
static func ellipse_arc(c: Vector2, axes: Vector2, dir: Vector2, a0: float, a1: float, n: int) -> PackedVector2Array:
	var across: Vector2 = dir.orthogonal()
	var out: PackedVector2Array = PackedVector2Array()
	for k: int in n + 1:
		var a: float = lerpf(a0, a1, float(k) / n)
		out.append(c + across * cos(a) * axes.x + dir * sin(a) * axes.y)
	return out


## Which side of a ring (along the projected heading `dir`) is the near half: +1 or -1. A tube
## coming toward the camera (depth rising) shows the near half of each ring on the side it came
## from.
static func near_side(tangent: Vector3) -> float:
	return -1.0 if tangent.z > 0.0 else 1.0


## Segment indices (each with a depth) sorted back to front.
static func back_to_front(depths: PackedFloat32Array) -> PackedInt32Array:
	var idx: Array = range(depths.size())
	idx.sort_custom(func(a: int, b: int) -> bool: return depths[a] < depths[b])
	return PackedInt32Array(idx)
