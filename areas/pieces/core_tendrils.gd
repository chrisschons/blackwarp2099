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
## lumps (Array of indices) }. Lumps follow their tendril in the list.
static func make(seed: int, def: TendrilDef, size: Vector2) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "tendrils"])
	var out: Array[Dictionary] = []
	for i: int in def.count:
		var root: Vector3 = Vector3(rng.randf() * size.x, rng.randf() * size.y,
			def.root_depth * (1.0 + rng.randf_range(-def.root_spread, def.root_spread)))
		var knob: bool = rng.randf() < def.knob_share
		var end_depth: float = def.front_depth
		if knob:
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
			# Along: reaches out across the area; depth: comes forward fastest near the end, so the
			# tube spends its length near the play layer (where it reads best).
			var xy: Vector2 = Vector2(root.x, root.y) + dir * reach * t
			xy += side * (sin(t * PI) * bend_a + sin(t * TAU) * bend_b * 0.5)
			var d: float = lerpf(root.z, end_depth, 1.0 - pow(1.0 - t, 1.6))
			ctrl.append(Vector3(xy.x, xy.y, d))
		var r_front: float = rng.randf_range(def.radius.x, def.radius.y)
		var item: Dictionary = { "ctrl": with_phantoms(ctrl), "knob": knob, "parent": -1, "r_root": r_front * def.taper,
			"r_front": r_front, "hue": rng.randf(), "lumps": [] }
		var me: int = out.size()
		out.append(item)
		if knob:
			var nl: int = rng.randi_range(def.lumps.x, def.lumps.y)
			var tip: Vector3 = ctrl[n - 1]
			var back: Vector3 = (flat(ctrl[n - 1]) - flat(ctrl[n - 2])).normalized()
			var knob_r: float = r_front * def.knob_swell
			for l: int in nl:
				# Out of the knob's front, splayed: a short tube with its own rings and cap.
				var a: Vector3 = (back + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-0.6, 0.6))).normalized()
				var len: float = knob_r * def.lump_length * rng.randf_range(0.7, 1.2)
				var from: Vector3 = tip
				var to_flat: Vector3 = flat(tip) + a * len
				var to: Vector3 = Vector3(to_flat.x, to_flat.y, to_flat.z / depth_world())
				var mid_flat: Vector3 = flat(tip).lerp(to_flat, 0.5) + Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), 0) * len * 0.25
				var mid: Vector3 = Vector3(mid_flat.x, mid_flat.y, mid_flat.z / depth_world())
				var lr: float = knob_r * def.lump_radius
				(item.lumps as Array).append(out.size())
				out.append({ "ctrl": with_phantoms(PackedVector3Array([from, mid, to])), "knob": true, "parent": me,
					"r_root": lr, "r_front": lr * 0.85, "hue": item.hue, "lumps": [] })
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
