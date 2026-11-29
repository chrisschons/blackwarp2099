class_name CoreInk
extends RefCounted
## The planet core's ink tendrils in the area (plans/planet-core.md PC7–PC9), all static so it can
## be tested: making them from a seed (each an InkTendril shape sprawling out of the globe, its plane
## point pinned to an anchor in the world) and where they show as you fly (real parallax: a point at
## u moves parallax(u) of the way with the world, so the origin stays on the globe, the plane point
## stays on its anchor and the end leads the world a little). CoreField draws them.


## The tendrils for `seed`: [{ at (anchor, world), s (InkTendril.make, coordinates from the globe's
## middle), half (the plane shape's index), a_rel (its point), solid (outline round the anchor),
## reach }]. `globe_r`: the globe's radius in the reference view; anchors keep def.door_clear from
## `doors` and def.crossing_gap from each other (edge to edge, round the loop).
static func make(seed: int, def: InkTendrilDef, size: Vector2, globe_r: float, doors: Array[Vector2] = []) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "ink"])
	var out: Array[Dictionary] = []
	for i: int in def.count:
		var origin: Vector2 = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * globe_r * def.root_area
		var way: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		var s: Dictionary = InkTendril.make(rng.randi(), def, origin, origin + way * 6000.0)
		var us: PackedFloat32Array = s.u
		if us.size() < 2:
			continue
		var half: int = half_index(us, def.plane)
		var solid: PackedVector2Array = solid_of(s, def, half)
		var reach: float = 0.0
		for q: Vector2 in solid:
			reach = maxf(reach, q.length())
		var t: Dictionary = { "s": s, "half": half, "a_rel": (s.pos as PackedVector2Array)[half], "solid": solid,
			"reach": reach, "seed": rng.randi(), "sway_ph": Vector2(rng.randf() * TAU, rng.randf() * TAU),
			"kick_sign": -1.0 if rng.randf() < 0.5 else 1.0 }
		for attempt: int in 10:
			var at: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
			if fits(at, reach, out, doors, def, size):
				t.at = at
				out.append(t)
				break
	return out


## Room for an anchor at `at` reaching `reach`: clear of the doors and the other anchors.
static func fits(at: Vector2, reach: float, taken: Array[Dictionary], doors: Array[Vector2], def: InkTendrilDef, size: Vector2) -> bool:
	for d: Vector2 in doors:
		if at.distance_to(Area.nearest_copy(d, at, size)) < def.door_clear + reach:
			return false
	for o: Dictionary in taken:
		if gap_between(at, reach, o.at, o.reach, size) < def.crossing_gap:
			return false
	return true


## The space between two solids round the loop (edge to edge, each taken as a circle of its reach).
static func gap_between(a: Vector2, ra: float, b: Vector2, rb: float, size: Vector2) -> float:
	return a.distance_to(Area.nearest_copy(b, a, size)) - ra - rb


## The first shape at or past the plane.
static func half_index(us: PackedFloat32Array, plane: float) -> int:
	for i: int in us.size():
		if us[i] >= plane:
			return i
	return us.size() - 1


## The solid at the play layer: the convex outline of the shapes in def.solid_band, round the plane
## shape's point (so it sits on the anchor).
static func solid_of(s: Dictionary, def: InkTendrilDef, half: int) -> PackedVector2Array:
	var pos: PackedVector2Array = s.pos
	var us: PackedFloat32Array = s.u
	var rs: PackedFloat32Array = s.r
	var coef: PackedFloat32Array = s.coef
	var pts: PackedVector2Array = PackedVector2Array()
	var mid: Vector2 = pos[half]
	for i: int in us.size():
		if us[i] < def.solid_band.x and i != half:
			continue
		if us[i] > def.solid_band.y and i != half:
			break
		for q: Vector2 in InkTendril.outline(pos[i] - mid, rs[i], coef, i * InkTendril.HARMONICS * 2, 24, def.min_scale):
			pts.append(q)
	var hull: PackedVector2Array = Geometry2D.convex_hull(pts)
	if hull.size() > 1 and hull[0] == hull[hull.size() - 1]:
		hull.resize(hull.size() - 1)
	return hull


## How much a point at u moves with the world: 0 at the origin, 1 at the plane, front_parallax at
## the end. (fx/ink_tendril.gdshader's twin.)
static func parallax(u: float, def: InkTendrilDef) -> float:
	if u <= def.plane:
		return u / maxf(def.plane, 1e-4)
	return 1.0 + (def.front_parallax - 1.0) * (u - def.plane) / maxf(1.0 - def.plane, 1e-4)


## How far the camera is from the tendril's reference view: the anchor's copy nearest the camera
## `cam` less where the plane point shows with nothing moved (the globe's middle `g` + a_rel).
static func delta(anchor: Vector2, cam: Vector2, g: Vector2, a_rel: Vector2, size: Vector2, looping: bool) -> Vector2:
	var a: Vector2 = Area.nearest_copy(anchor, cam, size) if looping else anchor
	return a - g - a_rel


## Where a shape point `p_rel` (from the globe's middle) at u shows: g + p_rel + Δ × parallax(u).
static func screen_at(p_rel: Vector2, u: float, g: Vector2, d: Vector2, def: InkTendrilDef) -> Vector2:
	return g + p_rel + d * parallax(u, def)


## A tendril's visibility by where its anchor's copy is from the camera (`rel`) in an area `size`
## big: 1 up to fade.x of the size, 0 from fade.y on (the farther axis counts).
static func loop_alpha(rel: Vector2, size: Vector2, fade: Vector2) -> float:
	var f: float = maxf(absf(rel.x) / maxf(size.x, 1.0), absf(rel.y) / maxf(size.y, 1.0))
	return 1.0 - smoothstep(fade.x, fade.y, f)
