class_name FoeArt
extends RefCounted
## Shapes the second batch of enemies share: speakers, guitars, leaves, jaws, crystals, soldiers. All flat colour with
## an ink edge, drawn in the enemy's own coordinates. They leave the draw transform alone unless it says so.

const STEEL: Color = Color("#5b6478")
const STEEL_LIGHT: Color = Color("#8d98a8")
const AMP: Color = Color("#2b2733")
const LEAF: Color = Color("#5fae45")
const STEM: Color = Color("#3f7d35")
const FLESH: Color = Color("#d8385e")
const ICE: Color = Color("#bfeaff")
const HOT: Color = Color("#ffb03c")


## Points `pts` turned by `angle` and moved to `at`, scaled by `k`.
static func put(pts: PackedVector2Array, at: Vector2, angle: float = 0.0, k: float = 1.0, flip: float = 1.0) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for p: Vector2 in pts:
		out.append(at + Vector2(p.x, p.y * flip).rotated(angle) * k)
	return out


static func box(e: Enemy, at: Vector2, half: Vector2, fill: Color, angle: float = 0.0, line: float = 4.0) -> void:
	FoeKit.poly(e, put([-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)], at, angle), fill, line)


## A speaker cone; `k` (0 to 1) pushes it out.
static func cone(e: Enemy, at: Vector2, r: float, color: Color, k: float) -> void:
	e.draw_circle(at, r, FoeKit.INK)
	e.draw_circle(at, r * 0.88, Color("#4a4458"))
	e.draw_circle(at, r * (0.7 + 0.1 * k), FoeKit.INK)
	e.draw_circle(at, r * (0.6 + 0.12 * k), color.lerp(Color.WHITE, k * 0.7))
	e.draw_circle(at, r * (0.26 + 0.1 * k), FoeKit.INK)


## A speaker cabinet with a cone in it, corners and a grille line.
static func cabinet(e: Enemy, at: Vector2, half: Vector2, color: Color, k: float, angle: float = 0.0, body: Color = AMP) -> void:
	box(e, at, half * (1.0 + 0.05 * k), body, angle)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		e.draw_circle(at + (c * half * 0.84).rotated(angle), 3.5, STEEL_LIGHT)
	cone(e, at, minf(half.x, half.y) * 0.72, color, k)


## A guitar held at `at` with its neck along `angle`; `size`: half its body. `spiky`: a V.
static func guitar(e: Enemy, at: Vector2, angle: float, size: float, color: Color, spiky: bool, hot: float = 0.0) -> void:
	var up: float = -1.0 if cos(angle) < 0.0 else 1.0
	var neck: Vector2 = Vector2.from_angle(angle)
	e.draw_line(at, at + neck * size * 3.1, FoeKit.INK, size * 0.42 + 6.0)
	e.draw_line(at, at + neck * size * 3.0, Color("#b98552"), size * 0.42)
	var body: PackedVector2Array = [Vector2(0.9, -0.3), Vector2(-1.7, -1.25), Vector2(-0.75, 0), Vector2(-1.5, 1.05), Vector2(0.9, 0.34)] if spiky \
		else [Vector2(1.0, -0.55), Vector2(0.55, -0.4), Vector2(-0.1, -0.62), Vector2(-0.9, -0.95), Vector2(-1.4, -0.4), Vector2(-1.4, 0.45), Vector2(-0.9, 0.95), Vector2(-0.1, 0.62), Vector2(0.55, 0.5), Vector2(1.0, 0.6), Vector2(0.75, 0.0)]
	FoeKit.poly(e, put(body, at, angle, size, up), color.lerp(Color.WHITE, hot), 4.0)
	e.draw_circle(at + neck * size * -0.15, size * 0.24, FoeKit.INK)
	FoeKit.poly(e, put([Vector2(3.0, -0.32), Vector2(3.75, -0.5), Vector2(3.6, 0.3), Vector2(3.0, 0.32)], at, angle, size, up), color.darkened(0.3), 3.0)
	for i: int in 3:  # strings, shaking as it winds up
		var off: Vector2 = neck.orthogonal() * (i - 1) * size * 0.11
		e.draw_line(at + off - neck * size * 0.4, at + off + neck * size * 2.9 + neck.orthogonal() * sin(Time.get_ticks_msec() * 0.09 + i) * 3.0 * hot, FoeKit.CREAM, 1.5)


## A musical note.
static func note(e: Enemy, at: Vector2, size: float, color: Color) -> void:
	e.draw_line(at + Vector2(size * 0.4, 0), at + Vector2(size * 0.4, -size * 1.7), FoeKit.INK, size * 0.3 + 4.0)
	e.draw_line(at + Vector2(size * 0.4, -size * 1.6), at + Vector2(size * 1.1, -size * 1.1), FoeKit.INK, size * 0.35 + 4.0)
	FoeKit.disc(e, at, size * 0.5, color, 3.0)
	e.draw_line(at + Vector2(size * 0.4, 0), at + Vector2(size * 0.4, -size * 1.65), color, size * 0.3)
	e.draw_line(at + Vector2(size * 0.4, -size * 1.6), at + Vector2(size * 1.05, -size * 1.12), color, size * 0.35)


## A leaf from `at` along `angle`.
static func leaf(e: Enemy, at: Vector2, angle: float, long: float, wide: float, color: Color) -> void:
	if long < 2.0 or wide < 0.5:
		return
	FoeKit.poly(e, put([Vector2.ZERO, Vector2(0.3, -0.5 * wide / long), Vector2(0.65, -0.42 * wide / long), Vector2(1, 0), Vector2(0.65, 0.42 * wide / long), Vector2(0.3, 0.5 * wide / long)], at, angle, long), color, 3.0)
	e.draw_line(at, at + Vector2.from_angle(angle) * long * 0.8, FoeKit.INK, 2.0)


## A flytrap's head: two toothed lobes, hinged at `at`, opening along `angle`. `open`: 0 shut to 1 gaping.
static func jaws(e: Enemy, at: Vector2, angle: float, size: float, open: float, color: Color, inside: Color = FLESH) -> void:
	for s: float in [-1.0, 1.0]:
		var turn: float = angle + s * (0.08 + 0.85 * open)
		var lobe: PackedVector2Array = [Vector2(-0.15, 0)]
		for i: int in 9:
			var u: float = i / 8.0
			lobe.append(Vector2(u * 2.0 - 0.1, s * (0.78 * sin(PI * minf(1.0, u * 0.92 + 0.08)) + 0.06)))
		for i: int in 5:  # teeth along the inner edge
			var x: float = 0.45 + i * 0.36
			FoeKit.poly(e, put([Vector2(x - 0.12, 0), Vector2(x + 0.12, 0), Vector2(x + 0.04, -s * 0.42)], at, turn, size), FoeKit.CREAM, 2.0)
		FoeKit.poly(e, put(lobe, at, turn, size), color, 4.0)
		var gum: PackedVector2Array = [Vector2(0.15, 0), Vector2(1.75, 0), Vector2(1.4, s * 0.3), Vector2(0.5, s * 0.34)]
		FoeKit.poly(e, put(gum, at, turn, size), inside, 2.0)


## A shard of ice from `at` along `angle`.
static func shard(e: Enemy, at: Vector2, angle: float, long: float, wide: float, color: Color = ICE) -> void:
	FoeKit.poly(e, put([Vector2(0, -wide * 0.5), Vector2(long * 0.62, -wide * 0.42), Vector2(long, 0), Vector2(long * 0.62, wide * 0.42), Vector2(0, wide * 0.5)], at, angle), color, 3.0)
	e.draw_line(at + Vector2.from_angle(angle) * long * 0.12, at + Vector2.from_angle(angle) * long * 0.8, Color.WHITE, 2.5)


## A stem between two points, bowed sideways by `bow`.
static func stem(e: Enemy, a: Vector2, b: Vector2, bow: float, r0: float, r1: float, color: Color = STEM) -> void:
	if a.distance_to(b) < 2.0:
		return
	var side: Vector2 = (b - a).orthogonal().normalized() * bow
	var pts: PackedVector2Array = []
	for i: int in 9:
		var u: float = i / 8.0
		pts.append(a.lerp(b, u) + side * sin(u * PI))
	FoeKit.limb(e, pts, r0, r1, color)


## A little flying soldier, facing `s` (1 right): jet pack, body, helmet. What it holds is drawn after.
static func trooper(e: Enemy, at: Vector2, r: float, s: float, col: Color, visor: Color, t: float, jets: bool = true) -> void:
	var dark: Color = col.darkened(0.4)
	if jets:
		for x: float in [-0.75, -0.45]:
			var far: float = r * (0.9 + 0.3 * sin(t * 40.0 + x * 9.0))
			e.draw_colored_polygon([at + Vector2((x - 0.16) * s, 0.5) * r, at + Vector2((x + 0.16) * s, 0.5) * r, at + Vector2(x * s * r, r * 0.5 + far)], HOT)
	box(e, at + Vector2(-0.62 * s, 0.05) * r, Vector2(0.3, 0.5) * r, dark, 0.0, 3.0)
	for leg: float in [-0.28, 0.24]:
		FoeKit.limb(e, [at + Vector2(leg * s, 0.5) * r, at + Vector2((leg + 0.1) * s, 0.95) * r, at + Vector2((leg - 0.12) * s, 1.4) * r], r * 0.17, r * 0.14, dark)
	FoeKit.poly(e, put([Vector2(-0.5 * s, -0.45), Vector2(0.45 * s, -0.5), Vector2(0.58 * s, 0.05), Vector2(0.34 * s, 0.65), Vector2(-0.4 * s, 0.65)], at, 0.0, r), col, 3.0)
	var head: Vector2 = at + Vector2(0.08 * s, -0.86) * r
	FoeKit.disc(e, head, r * 0.42, col, 3.0)
	FoeKit.poly(e, put([Vector2(0.02 * s, -0.18), Vector2(0.46 * s, -0.1), Vector2(0.4 * s, 0.14), Vector2(0.02 * s, 0.1)], head, 0.0, r), visor, 2.0)


## Which way is up for something growing on a surface (worked out once).
static func up_of(e: Enemy) -> Vector2:
	if not e.state.has("up"):
		var solids: Solids = FoeKit.solids_of(e)
		e.state.up = solids.normal_at(e.position, e.def.radius * 3.0, Vector2.UP) if solids != null else Vector2.UP
	return e.state.up


## Digs in on the ground under you, a little to one side, and grows there (the big plants, when you're too far off).
static func root_near(e: Enemy, side: float = 260.0) -> bool:
	var solids: Solids = FoeKit.solids_of(e)
	var p: Vector2 = Combat.current.player.position
	for x: float in [side, -side, side * 0.4, -side * 0.4, 0.0]:
		var from: Vector2 = p + Vector2(x, 0)
		if solids == null or solids.has_point(from):
			continue
		var y: float = FoeKit.floor_y(solids, from, 1500.0)
		if is_nan(y):
			continue
		FoeKit.dirt(Combat.current, e.position, Vector2.UP, 14, 1.4)
		e.position = Vector2(from.x, y - e.def.radius * 0.8)
		e.state.up = Vector2.UP
		FoeKit.dirt(Combat.current, e.position, Vector2.UP, 18, 1.8)
		Combat.current.add_shake(6.0)
		return true
	return false


## 1 facing right, -1 left.
static func side_of(to: Vector2) -> float:
	return -1.0 if to.x < 0.0 else 1.0
