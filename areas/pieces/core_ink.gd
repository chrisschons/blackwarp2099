class_name CoreInk
extends RefCounted
## The planet core's ink tendrils in the area (plans/planet-core.md PC7–PC9), all static so it can
## be tested: making them from a seed (each an InkTendril shape sprawling out of the globe, its plane
## point pinned to an anchor in the world) and where they show as you fly (real parallax: a point at
## u moves parallax(u) of the way with the world, so the origin stays on the globe, the plane point
## stays on its anchor and the end leads the world a little). CoreField draws them.


## The tendrils for `seed`: [{ spawn (where it starts, world), at (its anchor: spawn + a_rel,
## wrapped into the area), s (InkTendril.make, coordinates from the spawn point), half (the plane
## shape's index), a_rel (its point), solid (outline round the anchor), reach, length, side, ... }].
## Anchors keep def.door_clear from `doors` and def.crossing_gap from each other (edge to edge,
## round the loop).
static func make(seed: int, def: InkTendrilDef, size: Vector2, doors: Array[Vector2] = []) -> Array[Dictionary]:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash([seed, "ink"])
	var out: Array[Dictionary] = []
	for i: int in def.count:
		var way: Vector2 = Vector2.from_angle(rng.randf() * TAU)
		var s: Dictionary = InkTendril.make(rng.randi(), def, Vector2.ZERO, way * 6000.0)
		var us: PackedFloat32Array = s.u
		if us.size() < 2:
			continue
		var half: int = half_index(us, def.plane)
		var solid: PackedVector2Array = solid_of(s, def, half)
		var reach: float = 0.0
		for q: Vector2 in solid:
			reach = maxf(reach, q.length())
		var path: PackedVector2Array = s.path
		var length: float = 0.0
		for k: int in range(1, path.size()):
			length += path[k - 1].distance_to(path[k])
		var pos: PackedVector2Array = s.pos
		var side: Vector2 = (pos[pos.size() - 1] - pos[0]).normalized().orthogonal()
		var t: Dictionary = { "s": s, "half": half, "length": length, "a_rel": (s.pos as PackedVector2Array)[half], "solid": solid,
			"reach": reach, "seed": rng.randi(), "sway_ph": Vector2(rng.randf() * TAU, rng.randf() * TAU),
			"kick_sign": -1.0 if rng.randf() < 0.5 else 1.0 }
		t.side = side * float(t.kick_sign)
		for attempt: int in 10:
			var spawn: Vector2 = Vector2(rng.randf() * size.x, rng.randf() * size.y)
			var at: Vector2 = Area.wrap_point(spawn + (t.a_rel as Vector2), size)
			if fits(at, reach, out, doors, def, size):
				t.spawn = spawn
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


## Where the tendril's start shows with the camera at `cam`: its spawn point's copy nearest the
## camera, moved origin_parallax of the way with the world (far back, so it drifts slowly).
static func origin_at(spawn: Vector2, cam: Vector2, size: Vector2, looping: bool, def: InkTendrilDef) -> Vector2:
	var sc: Vector2 = Area.nearest_copy(spawn, cam, size) if looping else spawn
	return cam + (sc - cam) * def.origin_parallax


## How far the camera is from the tendril's reference view (the camera on its spawn point): its
## anchor's copy (the spawn copy + a_rel) less where the plane point shows with nothing moved (the
## start `o` + a_rel).
static func delta(spawn: Vector2, cam: Vector2, o: Vector2, a_rel: Vector2, size: Vector2, looping: bool) -> Vector2:
	var sc: Vector2 = Area.nearest_copy(spawn, cam, size) if looping else spawn
	return sc + a_rel - o - a_rel


## Where a shape point `p_rel` (from the start) at u shows: o + p_rel + Δ × parallax(u).
static func screen_at(p_rel: Vector2, u: float, g: Vector2, d: Vector2, def: InkTendrilDef) -> Vector2:
	return g + p_rel + d * parallax(u, def)


## Where the tendril `t`'s end shape's middle shows: screen_at for the last shape plus the shader's
## sway and the big pulse's kick (none round the plane, full at the end), so a Tear can sit on it.
## since_big: seconds since the last big pulse (negative: none).
static func end_at(t: Dictionary, o: Vector2, d: Vector2, def: InkTendrilDef, pulse: PulseDef, time: float, since_big: float) -> Vector2:
	var pos: PackedVector2Array = t.s.pos
	return shape_at(t, pos.size() - 1, o, d, def, pulse, time, since_big)


## The shape where the tendril starts showing: the first at or past root_fade (the cutoff).
static func cut_index(t: Dictionary, def: InkTendrilDef) -> int:
	return half_index(t.s.u, def.root_fade)


## Where shape i's middle shows, sway and kick included (end_at for any shape).
static func shape_at(t: Dictionary, i: int, o: Vector2, d: Vector2, def: InkTendrilDef, pulse: PulseDef, time: float, since_big: float) -> Vector2:
	var pos: PackedVector2Array = t.s.pos
	var us: PackedFloat32Array = t.s.u
	var u: float = us[i]
	var p: Vector2 = screen_at(pos[i], u, o, d, def)
	if pulse == null:
		return p
	var w: float = sway_weight(u, def)
	var length: float = t.get("length", 0.0)
	var since: float = since_big - u * length / maxf(pulse.big_speed, 1.0)
	return p + pulse.sway_at(w, time, t.get("sway_ph", Vector2.ZERO)) \
		+ (t.get("side", Vector2.ZERO) as Vector2) * pulse.big_shift * pulse.kick(since) * w


## The end shape's radius (a Tear's rect is sized from it).
static func end_radius(t: Dictionary) -> float:
	var rs: PackedFloat32Array = t.s.r
	return rs[rs.size() - 1] if not rs.is_empty() else 0.0


## A tendril's visibility by how stretched it is (its delta): 1 up to max_stretch.x, 0 from .y on.
## With stretch_fade off: 1 until just before the spawn point's copy flips (half the area's smaller
## side away, which makes the delta (1 − origin_parallax) of that), then 0.
static func stretch_alpha(d: Vector2, def: InkTendrilDef, size: Vector2 = Vector2.ZERO) -> float:
	if not def.stretch_fade and size != Vector2.ZERO:
		var flip: float = minf(size.x, size.y) * 0.5 * (1.0 - def.origin_parallax)
		return 1.0 if d.length() < flip * 0.97 else 0.0
	return 1.0 - smoothstep(def.max_stretch.x, def.max_stretch.y, d.length())


## How much a point at u sways and is kicked (PC9; the shader's twin): none at the origin, more
## toward the end, and none round the plane (u within sway_hold of it) so the solid stays true.
static func sway_weight(u: float, def: InkTendrilDef) -> float:
	var hold: float = smoothstep(def.sway_hold, def.sway_hold * 2.5, absf(u - def.plane))
	return clampf(u, 0.0, 1.0) * hold


## The most a pulse may swell a shape at u (radius ×): max_crossing_swell at the plane, loosening
## over swell_ease of u either side, so a pulse can't trap the player at the solid.
static func swell_cap(u: float, def: InkTendrilDef, pulse: PulseDef) -> float:
	return 1.0 + pulse.max_crossing_swell + smoothstep(0.0, def.swell_ease, absf(u - def.plane)) * 10.0
