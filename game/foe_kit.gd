class_name FoeKit
extends RefCounted
## Shared pieces for enemy brains (plans/dungeons.md DG4c): walking on terrain, beams, rings of shots, shields
## and the shapes they're drawn with. Each brain keeps its own numbers and its enemy's `state`.

const INK: Color = Color("#0b0a12")
const CREAM: Color = Color("#ece4d0")
const DIRT: Color = Color("#b8ab99")
const SHIELD: Color = Color("#7fe3ff")


# ---------------- moving ----------------

static func solids_of(e: Enemy) -> Solids:
	var room: Area = Area.current(e)
	return room.solids if room != null else null


## The top of the ground under p, within `reach` below it (NAN: none). p in solid: the top of that, if
## it's within `reach` above.
static func floor_y(solids: Solids, p: Vector2, reach: float) -> float:
	var y: float = 0.0
	if solids.has_point_fast(p):
		while y < reach:
			y += 6.0
			if not solids.has_point_fast(p - Vector2(0, y)):
				while not solids.has_point_fast(p - Vector2(0, y - 1.0)):
					y -= 1.0
				return p.y - y + 1.0
		return NAN
	while y <= reach:
		if solids.has_point_fast(p + Vector2(0, y)):
			while y > 0.0 and solids.has_point_fast(p + Vector2(0, y - 1.0)):
				y -= 1.0
			return p.y + y
		y += 6.0
	return NAN


## Which way it slides off ground at p steeper than about 60° (−1 left, 1 right, 0: it stands).
static func slide(solids: Solids, p: Vector2) -> float:
	var left: float = floor_y(solids, p + Vector2(-10, -20), 120.0)
	var right: float = floor_y(solids, p + Vector2(10, -20), 120.0)
	left = p.y + 100.0 if is_nan(left) else left
	right = p.y + 100.0 if is_nan(right) else right
	return signf(right - left) if absf(right - left) > 36.0 and maxf(left, right) > p.y + 16.0 else 0.0


## One step on foot at `vx`: it falls, lands, follows slopes and stops at walls (state.blocked). `tall`:
## from its middle down to its feet.
static func walk(e: Enemy, vx: float, tall: float, delta: float) -> void:
	var solids: Solids = solids_of(e)
	if solids == null:
		return
	e.vel.y = minf(e.vel.y + 1400.0 * delta, 900.0)
	var x: float = e.position.x + vx * delta
	e.state.blocked = vx != 0.0 and solids.has_point_fast(Vector2(x + signf(vx) * e.def.radius, e.position.y - tall * 0.9))
	if e.state.blocked:
		x = e.position.x
	var ground: float = floor_y(solids, Vector2(x, e.position.y), tall + maxf(14.0, e.vel.y * delta + 2.0))
	e.state.ground = not is_nan(ground)
	if e.state.ground:
		x += slide(solids, Vector2(x, ground)) * 200.0 * delta  # too steep to stand on
		e.position = Vector2(x, move_toward(e.position.y, ground - tall, maxf(absf(e.vel.y), 260.0) * delta))
		e.vel.y = 0.0
	else:
		e.position = Vector2(x, e.position.y + e.vel.y * delta)
	keep_in(e, e.def.radius)


## Keeps it inside the room.
static func keep_in(e: Enemy, margin: float) -> void:
	var room: Area = Area.current(e)
	if room != null:
		e.position = e.position.clamp(Vector2.ONE * margin, room.size - Vector2.ONE * margin)


## Body parts that follow the head like beads on a string, `spacing` apart.
static func follow(e: Enemy, spacing: float) -> void:
	var pts: PackedVector2Array = e.parts
	var before: Vector2 = e.position
	for i: int in pts.size():
		var d: Vector2 = pts[i] - before
		var l: float = d.length()
		pts[i] = before + (d / l * spacing if l > 0.01 else Vector2.DOWN * spacing)
		before = pts[i]
	e.parts = pts


## `count` body parts laid out behind it along -`dir`, shrinking from `r0` to `r1`.
static func grow_body(e: Enemy, count: int, spacing: float, dir: Vector2, r0: float, r1: float) -> void:
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in count:
		pts.append(e.position - dir * spacing * (i + 1))
		radii.append(lerpf(r0, r1, float(i) / maxf(1.0, count - 1)))
	e.parts = pts
	e.part_radius = radii


## Dirt thrown up along `dir`: plain dots. Enemy attacks use nothing fancier for now (no melting blobs,
## no halftone: test_foes checks).
static func dirt(combat: Combat, at: Vector2, dir: Vector2, count: int, power: float = 1.0) -> void:
	combat.fx.ink(at, dir, DIRT, count, power)


# ---------------- turning round ----------------

## Which way it faces (`side`: −1 or 1). The turn itself is instant (state.side: draw the body with that);
## what it carries swings over after it and settles: see trailing() and carried(). Call it every step.
static func turn_to(e: Enemy, side: float, delta: float) -> void:
	side = -1.0 if side < 0.0 else 1.0
	e.state.side = side
	if not e.state.has("trail"):
		e.state.trail = PackedFloat32Array([side, 0.0, side, 0.0])
	var s: PackedFloat32Array = e.state.trail  # a quick spring and a slow one: where, how fast
	var left: float = minf(delta, 0.1)
	while left > 0.0:
		var dt: float = minf(left, 1.0 / 120.0)
		left -= dt
		for i: int in [0, 2]:
			var stiff: float = 260.0 if i == 0 else 95.0
			s[i + 1] += ((side - s[i]) * stiff - s[i + 1] * (21.0 if i == 0 else 11.5)) * dt
			s[i] += s[i + 1] * dt
	e.state.trail = s


## How far round a part it carries has swung, −1 to 1 and a little over (`lag`: 0 close to its body, 1 far out).
static func trailing(e: Enemy, lag: float = 0.0) -> float:
	var s: PackedFloat32Array = e.state.get("trail", PackedFloat32Array())
	return lerpf(s[0], s[2], lag) if s.size() == 4 else float(e.state.get("side", 1.0))


## Where a part drawn at p (facing right) is now: across to the other side in an arc, not all at once.
static func carried(e: Enemy, p: Vector2, lag: float = 0.0) -> Vector2:
	var k: float = trailing(e, lag)
	return Vector2(p.x * k, p.y + absf(p.x) * 0.35 * maxf(0.0, 1.0 - k * k))


# ---------------- dragging ----------------

## Drags the player toward `at`: `fast` px/s right there, half that at `reach` and nothing beyond (INF: the same
## from anywhere). `k`: how much of it now, 0 to 1. Terrain stops them.
static func suck(combat: Combat, at: Vector2, fast: float, reach: float, k: float, delta: float) -> void:
	var p: Player = combat.player
	var to: Vector2 = at - p.position
	var d: float = to.length()
	if k <= 0.0 or d > reach or d < 6.0 or p.fixed or p.dead or p.dashing():
		return
	p.move_and_collide(to / d * minf(d, fast * k * (1.0 if is_inf(reach) else lerpf(1.0, 0.5, d / reach)) * delta))


# ---------------- hurting ----------------

## How far a beam from `at` along `dir` gets before terrain stops it.
static func beam_length(solids: Solids, at: Vector2, dir: Vector2, reach: float) -> float:
	if solids == null:
		return reach
	var t: float = 0.0
	while t < reach:
		if solids.has_point_fast(at + dir * t):
			while t > 0.0 and solids.has_point_fast(at + dir * (t - 4.0)):
				t -= 4.0
			return maxf(0.0, t)
		t += 24.0
	return reach


## Hurts the player if they're within `half` of the line a–b. True if they were.
static func hurt_line(combat: Combat, a: Vector2, b: Vector2, half: float, damage: float = 1.0) -> bool:
	var p: Vector2 = combat.player.position
	var q: Vector2 = Geometry2D.get_closest_point_to_segment(p, a, b)
	if p.distance_to(q) > half + combat.player.radius():
		return false
	var away: Vector2 = (p - q).normalized() if p.distance_to(q) > 0.5 else (b - a).normalized().orthogonal()
	combat.hurt_player(away, damage)
	return true


## A full ring of n shots.
static func ring(e: Enemy, shot: ProjectileDef, n: int, speed: float, turn: float = 0.0, from: Vector2 = Vector2.ZERO) -> void:
	for i: int in n:
		e.shoot(shot, Vector2.from_angle(turn + TAU * i / n) * speed, from)


## A fan of n shots, `arc` wide, about `dir`.
static func fan(e: Enemy, shot: ProjectileDef, n: int, arc: float, speed: float, dir: Vector2, from: Vector2 = Vector2.ZERO) -> void:
	for i: int in n:
		var a: float = (float(i) / maxf(1.0, n - 1) - 0.5) * arc if n > 1 else 0.0
		e.shoot(shot, dir.rotated(a) * speed, from)


# ---------------- shields only a Beast attack breaks ----------------

## Is a hit going along n on the side a shield faces? (No `front`: it's all round. No n: a blast right
## on it, or a status; the shield takes it.)
static func covers(front: Vector2, arc: float, n: Vector2) -> bool:
	return front == Vector2.ZERO or n == Vector2.ZERO or absf((-n).angle_to(front)) <= arc


## The hit against a shield: a Beast attack breaks it (and still hurts), anything else bounces off. `front`:
## the shield only covers this side (its facing, within `arc` radians either way); ZERO: all round.
## Returns the damage that gets through.
static func shielded(e: Enemy, dmg: float, n: Vector2, source: HitSource, stun: float,
		front: Vector2 = Vector2.ZERO, arc: float = PI) -> float:
	if e.state.get("broken", false):
		return dmg
	if not covers(front, arc, n):
		return dmg
	if source != null and source.breaks_shields:
		e.state.broken = true
		e.state.stun = stun
		var c: Combat = Combat.current
		c.fx.sparks(e.position + front * e.def.radius, SHIELD, 14, 1.4)
		c.fx.ring(e.position, e.def.radius * 2.2, SHIELD)
		c.add_shake(5.0)
		Sfx.play(&"ice_shatter", e.position)
		return dmg
	bounce_off(e, n)
	return 0.0


## A hit that does nothing to it: the shield flares, with sparks and a clank.
static func bounce_off(e: Enemy, n: Vector2) -> void:
	e.state.block = 0.12
	if Engine.get_physics_frames() - int(e.state.get("block_f", -99)) > 3:  # (not a shower for every pellet)
		e.state.block_f = Engine.get_physics_frames()
		Combat.current.fx.sparks(e.position - n * e.def.radius * 1.3, SHIELD, 2, 0.6)
		Sfx.play(&"block", e.position)


## Counts down what shielded() set. True while it's stunned from its shield breaking.
static func stunned(e: Enemy, delta: float) -> bool:
	e.state.block = maxf(0.0, float(e.state.get("block", 0.0)) - delta)
	e.state.stun = maxf(0.0, float(e.state.get("stun", 0.0)) - delta)
	return e.state.stun > 0.0


## Stars over its head while it's stunned.
static func dizzy(e: Enemy, r: float, t: float) -> void:
	if float(e.state.get("stun", 0.0)) <= 0.0:
		return
	for i: int in 3:
		var a: float = t * 6.0 + TAU * i / 3.0
		var p: Vector2 = Vector2(cos(a) * r * 0.8, -r - 4.0 + sin(a) * 4.0)
		e.draw_circle(p, 5.0, INK)
		e.draw_circle(p, 3.0, Color("#ffe36a"))


## A shield all round: six panes that flare when hit.
static func draw_bubble(e: Enemy, r: float, t: float) -> void:
	if e.state.get("broken", false):
		dizzy(e, r, t)
		return
	var hit: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
	var pts: PackedVector2Array = []
	for i: int in 7:
		pts.append(Vector2.from_angle(t * 0.6 + TAU * i / 6.0) * r)
	e.draw_colored_polygon(pts.slice(0, 6), Color(SHIELD, 0.14 + 0.35 * hit))
	e.draw_polyline(pts, INK, 6.0)
	e.draw_polyline(pts, SHIELD.lerp(Color.WHITE, hit), 3.0)


# ---------------- shapes ----------------

static func disc(e: Enemy, p: Vector2, r: float, fill: Color, line: float = 2.0) -> void:
	e.draw_circle(p, r + line * 0.5, INK)
	e.draw_circle(p, r - line * 0.5, fill)


static func poly(e: Enemy, pts: PackedVector2Array, fill: Color, line: float = 2.0) -> void:
	e.draw_colored_polygon(pts, fill)
	pts.append(pts[0])
	e.draw_polyline(pts, INK, line)


## An eye looking along `look`.
static func eye(e: Enemy, p: Vector2, r: float, look: Vector2, lid: Color = Color.TRANSPARENT) -> void:
	disc(e, p, r, CREAM)
	e.draw_circle(p + look.limit_length(1.0) * r * 0.4, r * 0.45, INK)
	if lid.a > 0.0:
		e.draw_line(p + Vector2(-r, -r * 0.7), p + Vector2(r, -r * 0.35), lid, r * 0.5)


## A ribbon through `pts`, `half` wide each side at each of them (flames, limbs): flat colour, no caps.
static func ribbon(e: Enemy, pts: PackedVector2Array, half: PackedFloat32Array, color: Color) -> void:
	var colors: PackedColorArray = [color]
	var uvs: PackedVector2Array = []
	var a: Vector2
	var b: Vector2
	for i: int in pts.size():
		var along: Vector2 = pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var side: Vector2 = along.orthogonal().normalized() * half[i]
		var c: Vector2 = pts[i] + side
		var d: Vector2 = pts[i] - side
		if i > 0:
			e.draw_primitive([a, c, d, b], colors, uvs)
		a = c
		b = d


## A limb through `pts`, from `r0` thick (half) at its root to `r1` at its tip, with an ink edge.
static func limb(e: Enemy, pts: PackedVector2Array, r0: float, r1: float, color: Color, line: float = 3.0) -> void:
	var inner: PackedFloat32Array = []
	var outer: PackedFloat32Array = []
	for i: int in pts.size():
		inner.append(lerpf(r0, r1, float(i) / maxf(1.0, pts.size() - 1)))
		outer.append(inner[i] + line)
	ribbon(e, pts, outer, INK)
	e.draw_circle(pts[-1], r1 + line, INK)
	ribbon(e, pts, inner, color)
	e.draw_circle(pts[-1], r1, color)


## A thin aiming line that closes in as `k` goes 0 → 1.
static func aim_line(e: Enemy, a: Vector2, b: Vector2, k: float, color: Color) -> void:
	e.draw_line(a, b, Color(color, 0.15 + 0.45 * k), lerpf(14.0, 2.0, k))
	e.draw_line(a, b, Color(1, 1, 1, 0.3 * k), 1.5)


## A thick beam: ink edge, colour, white core.
static func beam(e: Enemy, a: Vector2, b: Vector2, width: float, color: Color, t: float) -> void:
	var w: float = width * (1.0 + 0.08 * sin(t * 50.0))
	e.draw_line(a, b, INK, w + 8.0)
	e.draw_line(a, b, color, w)
	e.draw_line(a, b, Color.WHITE, w * 0.4)
	e.draw_circle(a, w * 0.75, color)
	e.draw_circle(b, w * (0.8 + 0.2 * sin(t * 40.0)), color)
	e.draw_circle(b, w * 0.45, Color.WHITE)


## White on its blinks while it's winding up (k: 0 → 1, blinking faster).
static func blink(col: Color, k: float) -> Color:
	return Color.WHITE if k > 0.0 and fmod(k * k * 9.0, 1.0) > 0.5 else col


## How white part i of a long body is from a hit (-1: its head). A shot lights up only where it hit, anything else
## all of it but faintly: a whole wyrm going white at every shot flickered.
static func lit_of(e: Enemy, i: int) -> float:
	if e.flash <= 0.0:
		return 0.0
	if e.flash_part == Enemy.FLASH_ALL:
		return 0.3
	var off: int = absi(e.flash_part - i)
	return 1.0 if off == 0 else (0.5 if off == 1 else 0.0)
