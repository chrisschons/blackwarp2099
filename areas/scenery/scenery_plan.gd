@tool
class_name SceneryPlan
## Where scenery bits go along a line of terrain: the rules, with no nodes (SceneryEdge makes the bits).

enum Facing { FLOOR, WALL, CEILING }
enum Row { BEHIND, ON, FRONT }
## Surfaces flatter than about 50° are floor or ceiling, the rest wall.
const FLAT: float = 0.64
## How far round a point the surface's direction is averaged (px).
const FEEL: float = 10.0


## What a surface is, by its normal (pointing out of the terrain).
static func facing(n: Vector2) -> Facing:
	if n.y < -FLAT:
		return Facing.FLOOR
	if n.y > FLAT:
		return Facing.CEILING
	return Facing.WALL


## A line's length up to each of its points.
static func lengths(line: PackedVector2Array) -> PackedFloat32Array:
	var out: PackedFloat32Array = [0.0]
	for i: int in line.size() - 1:
		out.append(out[i] + line[i].distance_to(line[i + 1]))
	return out


static func at(line: PackedVector2Array, sums: PackedFloat32Array, s: float) -> Vector2:
	s = clampf(s, 0.0, sums[-1])
	var i: int = clampi(sums.bsearch(s) - 1, 0, line.size() - 2)
	var span: float = sums[i + 1] - sums[i]
	return line[i].lerp(line[i + 1], (s - sums[i]) / span if span > 0.0 else 0.0)


## Twice the signed area: above 0 when the outline goes round clockwise on screen (y down).
static func turn(poly: PackedVector2Array) -> float:
	var a: float = 0.0
	for i: int in poly.size():
		a += poly[i].cross(poly[(i + 1) % poly.size()])
	return a


## A line's normal at `s`: out of a closed outline, or up from an open line drawn left to right.
static func normal(line: PackedVector2Array, sums: PackedFloat32Array, s: float, side: float) -> Vector2:
	var t: Vector2 = at(line, sums, s + FEEL) - at(line, sums, s - FEEL)
	return t.normalized().orthogonal() * side if t != Vector2.ZERO else Vector2.UP


## The bits along `line` (an outline when `closed`): Array of { def, at, normal, angle, size, version, row,
## flip }, the biggest first. The same seed gives the same bits. `density` × how many. `free(p)`: whether a
## point just out of the surface is open (not inside other terrain or off the area). `sizes`: × how big, by
## file name (SceneryKit.sizes).
static func grow(line: PackedVector2Array, closed: bool, defs: Array[SceneryBitDef], seed: int,
		density: float = 1.0, free: Callable = Callable(), sizes: Dictionary = {}) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if line.size() < 2 or density <= 0.0:
		return out
	var pts: PackedVector2Array = line.duplicate()
	if closed:
		pts.append(line[0])
	var side: float = 1.0 if not closed or turn(line) > 0.0 else -1.0
	var sums: PackedFloat32Array = lengths(pts)
	for d: SceneryBitDef in defs:
		if d == null:
			continue
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = hash([seed, d.id() if d.resource_path != "" else d.name])  # (each its own: adding a kind moves no other)
		var big: float = sizes.get(StringName(d.resource_path.get_file().get_basename()), 1.0) if not sizes.is_empty() else 1.0
		var gap: float = maxf(4.0, d.every * big / density)
		var s: float = rng.randf() * gap
		while s < sums[-1]:
			var many: int = rng.randi_range(1, d.clump)
			for i: int in many:
				var here: float = s + i * d.size.x * big * 0.55 * rng.randf_range(0.7, 1.2)
				# (all the rolls first, so a spot that's taken doesn't change the ones after it)
				var k: float = rng.randf_range(d.scale_min, maxf(d.scale_min, d.scale_max)) * (1.0 if i == 0 else 0.75) * big
				var lean: float = deg_to_rad(rng.randf_range(-d.lean, d.lean))
				var version: int = rng.randi() % 1000
				var roll: float = rng.randf()
				var mirrored: bool = rng.randf() < 0.5
				if here >= sums[-1]:
					continue
				var p: Vector2 = at(pts, sums, here)
				var n: Vector2 = normal(pts, sums, here, side)
				if not d.fits(n) or (free.is_valid() and not free.call(p + n * 8.0)):
					continue
				out.append({ "def": d, "at": p, "normal": n, "angle": angle_for(d.grows, n) + lean, "size": k,
					"version": version, "row": row_for(d, roll), "flip": mirrored })
			s += gap * rng.randf_range(0.5, 1.5)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.def.size.y * a.size > b.def.size.y * b.size)
	return out


## How far a bit is turned from upright on a surface facing `n`.
static func angle_for(grows: SceneryBitDef.Grows, n: Vector2) -> float:
	return n.angle() + PI / 2.0 if grows == SceneryBitDef.Grows.OUT else 0.0


static func row_for(d: SceneryBitDef, roll: float) -> Row:
	if roll < d.in_front:
		return Row.FRONT
	return Row.BEHIND if roll < d.in_front + d.behind else Row.ON


## The runs of floor along an outline (each left to right), for the crust.
static func floors(line: PackedVector2Array, closed: bool, free: Callable = Callable(), step: float = 14.0) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	if line.size() < 2:
		return out
	var pts: PackedVector2Array = line.duplicate()
	if closed:
		pts.append(line[0])
	var side: float = 1.0 if not closed or turn(line) > 0.0 else -1.0
	var sums: PackedFloat32Array = lengths(pts)
	var run: PackedVector2Array = []
	var s: float = 0.0
	while s <= sums[-1]:
		var p: Vector2 = at(pts, sums, s)
		var n: Vector2 = normal(pts, sums, s, side)
		if facing(n) == Facing.FLOOR and (not free.is_valid() or free.call(p + n * 8.0)):
			run.append(p)
		else:
			if run.size() > 2:
				out.append(run)
			run = []
		s += step
	if run.size() > 2:
		out.append(run)
	for i: int in out.size():
		if out[i][0].x > out[i][-1].x:
			out[i].reverse()
	return out
