@tool
class_name WarpWyrmBrain
extends BossBrain
## A huge black wyrm that swims through the warp. Any solid terrain will do for a way out, however thin: a hole
## tears open in it, the wyrm comes through, over you, and goes in at another hole; or it only rears up out of
## one, spits at you and sinks again. Only what's between the holes is there to hit, or to touch. Purple fire
## burns at them a while after.

@export_range(1, 60, 1) var segments: int = 22
## Between parts, as a share of its radius.
@export_range(0.2, 3, 0.05) var spacing: float = 0.95
@export_range(0, 5, 0.05, "suffix:s") var warn: float = 1.15
@export var shot: ProjectileDef
@export_group("Holes")
## They open this far from you…
@export_range(0, 3000, 10, "suffix:px") var near_min: float = 230.0
@export_range(0, 3000, 10, "suffix:px") var near_max: float = 720.0
## …and the two this far apart.
@export_range(0, 3000, 10, "suffix:px") var apart_min: float = 420.0
@export_range(0, 20, 0.1, "suffix:s") var burn_time: float = 2.6
@export_group("Leap")
@export_range(0, 4000, 10, "suffix:px/s") var leap_speed: float = 1050.0
## Warp shots thrown up as it breaks through, and dripped on the way.
@export_range(0, 40, 1) var spray: int = 9
@export_range(0.02, 5, 0.01, "suffix:s") var drip_every: float = 0.22
@export_group("Rear up")
@export_range(0, 2000, 10, "suffix:px") var rear: float = 480.0
@export_range(0, 10, 0.1, "suffix:s") var rear_time: float = 3.6
@export_range(0.1, 5, 0.05, "suffix:s") var spit_every: float = 0.75
@export_range(1, 20, 1) var spit: int = 5

const VIOLET: Color = Color("#8a4dff")
const PALE: Color = Color("#e6d4ff")


func attacks() -> Array[StringName]:
	return [&"leap", &"leap", &"rear"]


func draw_reach() -> float:
	return 3200.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if out(e) else 0.0


## Is its head out of the warp?
static func out(e: Enemy) -> bool:
	return e.state.get("head_out", false)


func start(e: Enemy, _combat: Combat) -> void:
	var f: FoeFlames = FoeFlames.new(FoeFlames.WARP)
	f.rise = 120.0
	e.state.flames = f
	e.state.holes = []
	_leave(e)


## Into the warp: no body to hit or to touch.
func _leave(e: Enemy) -> void:
	var room: Area = Area.current(e)
	if room != null:
		e.position.y = room.size.y + 700.0
	e.vel = Vector2.ZERO
	e.parts = []
	e.part_radius = []
	e.state.head_out = false


## In there it keeps near you.
func idle(e: Enemy, combat: Combat, delta: float) -> void:
	e.position.x = move_toward(e.position.x, combat.player.position.x, speed * delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	var room: Area = Area.current(e)
	var p: Vector2 = combat.player.position
	var from: Dictionary = way_in(room, p, near_min, near_max, Vector2.INF, 0.0) if room != null else {}
	var to: Dictionary = way_in(room, p, near_min, near_max * 1.3, from.at, apart_min) if not from.is_empty() and attack == &"leap" else {}
	if from.is_empty():
		go(e, &"rest", 0.4)
		return
	if to.is_empty():  # nowhere to come down: it only looks out
		attack = &"rear"
	e.state.next = attack
	e.state.from = from
	e.state.to = to
	e.state.path = PackedVector2Array()
	var full: float = warn * (rage if angry(e) else 1.0)
	_hole(e, from, full + 0.5)
	go(e, &"warn", full)


## Somewhere on the outline of any terrain, `least` to `most` from p, open in front: { at, n } (n: out of it).
## Not within `apart` of `not_at`. Empty: there's none.
static func way_in(room: Area, p: Vector2, least: float, most: float, not_at: Vector2, apart: float) -> Dictionary:
	var solids: Solids = room.solids
	var inside: Rect2 = Rect2(Vector2.ZERO, room.size).grow(-40.0)
	for i: int in 60:
		var by: Vector2 = p + Vector2.from_angle(randf() * TAU) * randf_range(least, most)
		var edge: Dictionary = solids.nearest_edge(by, 320.0)
		if edge.is_empty():
			continue
		var on: Dictionary = solids.edge_point(edge)
		var at: Vector2 = on.point
		var n: Vector2 = on.normal
		var d: float = at.distance_to(p)
		if d < least * 0.8 or d > most * 1.2 or not inside.has_point(at) or (not_at != Vector2.INF and at.distance_to(not_at) < apart):
			continue
		# (not the very tip of a corner: a hole needs something to be in)
		if solids.has_point(at - n * 6.0) and not solids.has_point_fast(at + n * 24.0) and not solids.has_point_fast(at + n * 90.0):
			return { "at": at, "n": n }
	return {}


## Tears a hole there for this long.
func _hole(e: Enemy, on: Dictionary, secs: float) -> void:
	(e.state.holes as Array).append({ "at": on.at, "n": on.n, "t": secs, "age": 0.0 })


## Out of `a`, over `over`, into `b`: a smooth way there, as points.
static func arc_over(a: Vector2, an: Vector2, over: Vector2, b: Vector2, bn: Vector2, steps: int = 48) -> PackedVector2Array:
	var h: float = maxf(260.0, a.distance_to(b) * 0.45)
	var p1: Vector2 = a + an * h
	var p2: Vector2 = b + bn * h
	var by: Vector2 = ((over * 8.0 - a - b - (p1 + p2) * 3.0) / 6.0).limit_length(700.0)
	for n: Vector2 in [an, bn]:  # (never back through the terrain it came out of)
		var into: float = by.dot(n) + h * 0.7
		if into < 0.0:
			by -= n * into
	var out_: PackedVector2Array = []
	for i: int in steps + 1:
		out_.append(a.bezier_interpolate(p1 + by, p2 + by, b, float(i) / steps))
	return out_


static func length_of(path: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in range(1, path.size()):
		sum += path[i].distance_to(path[i - 1])
	return sum


## The points `gap` apart going back along `path` from `head` px along it, and that one first.
static func along(path: PackedVector2Array, head: float, count: int, gap: float) -> PackedVector2Array:
	var out_: PackedVector2Array = []
	out_.resize(count)
	var ends: PackedFloat32Array = [0.0]
	for i: int in range(1, path.size()):
		ends.append(ends[i - 1] + path[i].distance_to(path[i - 1]))
	for k: int in count:
		var s: float = clampf(head - k * gap, 0.0, ends[ends.size() - 1])
		var i: int = clampi(ends.bsearch(s), 1, path.size() - 1)
		var step: float = maxf(ends[i] - ends[i - 1], 0.001)
		out_[k] = path[i - 1].lerp(path[i], (s - ends[i - 1]) / step)
	return out_


## How much of a part is through, `s` px along a way `long` px from hole to hole (INF: there's no far one).
static func through(s: float, long: float, r: float) -> float:
	return clampf(minf(s, long - s) / r, 0.0, 1.0)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	match mode:
		&"warn":
			var full: float = warn * (rage if angry(e) else 1.0)
			e.tell = clampf(1.0 - e.state.t / full, 0.001, 1.0)
			var from: Dictionary = e.state.from
			if e.tell < 0.75 and e.state.next == &"leap":
				var to: Dictionary = e.state.to
				e.state.path = arc_over(from.at, from.n, combat.player.position, to.at, to.n)
			if randf() < delta * 26.0:
				_puff(e, from, 1, 0.6)
			if e.state.t <= 0.0:
				e.tell = 0.0
				_break_out(e, combat)
		&"leap":
			_leap(e, combat, delta)
		&"rear":
			_rear(e, combat, delta)


func _break_out(e: Enemy, combat: Combat) -> void:
	var from: Dictionary = e.state.from
	e.state.head = 0.0
	e.state.drip = 0.4
	e.state.landed = false
	var radii: PackedFloat32Array = []
	radii.resize(segments)
	e.part_radius = radii
	if e.state.next == &"leap":
		e.state.long = length_of(e.state.path)
		_hole(e, e.state.to, float(e.state.long) / leap_speed + 0.5)
		go(e, &"leap", 30.0)
		_place(e, e.state.path, e.state.long)
	else:
		e.state.spit = 0.9
		e.state.lean = 0.0
		go(e, &"rear", rear_time)
		_rear(e, combat, 0.0)
	_burst(e, combat, from)


## Through terrain, one way or the other: shots, chips, and it burns there.
func _burst(e: Enemy, combat: Combat, on: Dictionary) -> void:
	var at: Vector2 = on.at
	var n: Vector2 = on.n
	FoeKit.fan(e, shot, spray, 1.9, 560.0, n, at + n * 24.0 - e.position)
	for h: Dictionary in e.state.holes:
		if h.at == at:
			h.t = maxf(h.t, burn_time)
			h.burns = true
	_puff(e, on, 14, 1.5)
	FoeKit.dirt(combat, at + n * 6.0, n, 20, 1.8)
	combat.fx.sparks(at + n * 10.0, VIOLET, 16, 1.6)
	combat.add_shake(8.0)
	Sfx.play(&"beast_shockwave", at)


func _puff(e: Enemy, on: Dictionary, count: int, power: float) -> void:
	var side: Vector2 = (on.n as Vector2).orthogonal() * e.def.radius
	for i: int in count:
		(e.state.flames as FoeFlames).puff((on.at as Vector2) + side * randf_range(-1.0, 1.0), (on.n as Vector2) * randf_range(90.0, 260.0) * power, 24.0, 0.75, 1, 0.5)


## How big part i is drawn.
func size_of(e: Enemy, i: int) -> float:
	return e.def.radius * lerpf(0.95, 0.42, pow(float(i) / maxf(1.0, segments - 1), 1.6))


## Its head and parts along `path`; the ones not through yet, or gone in again, can't be hit or touched.
## False: none of it is out.
func _place(e: Enemy, path: PackedVector2Array, long: float) -> bool:
	var gap: float = e.def.radius * spacing
	var head: float = e.state.head
	var pts: PackedVector2Array = along(path, head, segments + 1, gap)
	var ahead: PackedVector2Array = along(path, head + 30.0, 1, gap)
	e.state.k = through(head, long, e.def.radius * 0.8)
	e.state.head_out = e.state.k > 0.3
	if ahead[0].distance_to(pts[0]) > 1.0:
		e.state.look = (ahead[0] - pts[0]).angle()
	e.position = pts[0]
	e.parts = pts.slice(1)
	var ks: PackedFloat32Array = []
	var radii: PackedFloat32Array = e.part_radius
	var any: bool = e.state.k > 0.0
	for i: int in segments:
		var k: float = through(head - (i + 1) * gap, long, e.def.radius * 0.8)
		ks.append(k)
		radii[i] = size_of(e, i) * k if k > 0.3 else -1000.0
		any = any or k > 0.0
	e.part_radius = radii
	e.state.ks = ks
	return any


func _leap(e: Enemy, combat: Combat, delta: float) -> void:
	var long: float = e.state.long
	var gap: float = e.def.radius * spacing
	e.state.head = float(e.state.head) + leap_speed * (1.15 if angry(e) else 1.0) * delta
	var any: bool = _place(e, e.state.path, long)
	e.state.drip -= delta
	if e.state.drip <= 0.0:
		e.state.drip = drip_every * (rage if angry(e) else 1.0)
		var i: int = randi() % segments
		if e.part_radius[i] > 0.0:
			e.shoot(shot, Vector2(randf_range(-120, 120), -140), e.parts[i] - e.position)
	if not e.state.landed and e.state.head >= long:
		e.state.landed = true
		_burst(e, combat, e.state.to)
	for h: Dictionary in e.state.holes:  # both stay open while it's coming through
		h.t = maxf(h.t, 0.4)
	if e.state.landed and (not any or float(e.state.head) - (segments + 1) * gap > long):
		_leave(e)
		rest(e)


func _rear(e: Enemy, combat: Combat, delta: float) -> void:
	var from: Dictionary = e.state.from
	var at: Vector2 = from.at
	var n: Vector2 = from.n
	var gone: float = rear_time - float(e.state.t)
	var k: float = smoothstep(0.0, 0.5, gone) * smoothstep(0.0, 0.6, e.state.t)
	var to: Vector2 = combat.player.position - at
	var side: Vector2 = n.orthogonal()
	e.state.lean = lerpf(e.state.lean, clampf(to.dot(side), -260.0, 260.0) + sin(e.clock * 2.4) * 50.0, minf(1.0, delta * 3.0))
	var path: PackedVector2Array = []  # up out of the hole, bent over toward you
	for i: int in 17:
		var u: float = i / 16.0
		path.append(at + n * rear * u + side * float(e.state.lean) * u * u)
	e.state.head = length_of(path) * k
	_place(e, path, INF)
	e.state.look = (combat.player.position - e.position).angle()
	for h: Dictionary in e.state.holes:
		h.t = maxf(h.t, 0.4)
	e.vel = Vector2.ZERO
	e.state.spit -= delta
	e.tell = clampf(1.0 - e.state.spit / 0.4, 0.0, 1.0) if e.state.t > 0.7 else 0.0
	if e.state.spit <= 0.0 and e.state.t > 0.7:
		e.state.spit = spit_every * (rage if angry(e) else 1.0)
		# Lobbed so the middle one comes down on you.
		var mouth: Vector2 = Vector2.from_angle(e.state.look) * e.def.radius
		var off: Vector2 = combat.player.position - e.position - mouth
		var time: float = clampf(off.length() / 620.0, 0.5, 1.4)
		var v: Vector2 = off / time - Vector2(0, 0.5 * shot.gravity * time) if shot != null else Vector2.ZERO
		for i: int in spit:
			e.shoot(shot, v.rotated((i - (spit - 1) * 0.5) * 0.13) * randf_range(0.95, 1.05), mouth)
	if e.state.t <= 0.0:
		_leave(e)
		rest(e)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var flames: FoeFlames = e.state.flames
	flames.step(delta)
	flames.hurt(combat)
	for h: Dictionary in e.state.holes:
		h.t -= delta
		h.age += delta
		if h.get("burns", false) and h.t > 0.3 and randf() < delta * 30.0:
			_puff(e, h, 1, 0.8)
	e.state.holes = (e.state.holes as Array).filter(func(h: Dictionary) -> bool: return h.t > 0.0)


func died(e: Enemy, combat: Combat) -> void:
	for i: int in e.parts.size():
		if e.part_radius[i] > 0.0:
			combat.fx.ring(e.parts[i], e.part_radius[i] * 1.4, VIOLET)
			combat.fx.sparks(e.parts[i], PALE, 6, 1.4)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("flames"):
		return true
	for h: Dictionary in e.state.holes:
		_draw_hole(e, h, t)
	if e.state.mode == &"warn":  # the way it'll come
		var path: PackedVector2Array = e.state.path
		for i: int in path.size() / 2:
			e.draw_line(path[i * 2] - e.position, path[mini(i * 2 + 1, path.size() - 1)] - e.position, Color(VIOLET, 0.6 * e.tell), 6.0)
	if e.state.has("ks") and not e.parts.is_empty():
		var hurt: bool = e.flash > 0.0
		var shell: Color = Color.WHITE if hurt else Color("#191022")
		var hot: Color = Color.WHITE if hurt else col
		for i: int in range(e.parts.size() - 1, -1, -1):
			var k: float = e.state.ks[i]
			if k > 0.05:
				var q: Vector2 = e.parts[i] - e.position
				var before: Vector2 = e.parts[i - 1] - e.position if i > 0 else Vector2.ZERO
				var a: float = (before - q).angle() if before.distance_to(q) > 1.0 else 0.0
				_ring_of_it(e, q, a, size_of(e, i) * k, i, hot, shell, t)
		if e.state.k > 0.05:
			_head(e, hot, shell, t, e.state.k)
		e.draw_set_transform(Vector2.ZERO)
	(e.state.flames as FoeFlames).draw(e)
	return true


## A tear in the terrain, seen side on.
func _draw_hole(e: Enemy, h: Dictionary, t: float) -> void:
	var open: float = smoothstep(0.0, 0.5, h.age) * smoothstep(0.0, 0.35, h.t)
	var r: float = e.def.radius * 1.5 * open
	if r < 4.0:
		return
	e.draw_set_transform((h.at as Vector2) - e.position, (h.n as Vector2).angle() + PI / 2.0, Vector2(1.0, 0.42))
	for layer: Array in [[1.16, FoeKit.INK], [1.08, PALE], [1.0, VIOLET], [0.8, Color("#3a1670")], [0.62, Color.BLACK]]:
		var pts: PackedVector2Array = []
		for i: int in 28:
			var a: float = TAU * i / 28.0
			pts.append(Vector2.from_angle(a) * r * layer[0] * (1.0 + 0.07 * sin(a * 5.0 + t * 8.0) + 0.05 * sin(a * 9.0 - t * 11.0)))
		e.draw_colored_polygon(pts, layer[1])
	e.draw_set_transform(Vector2.ZERO)


## One part: warp light under two black plates, with a seam between them.
func _ring_of_it(e: Enemy, q: Vector2, a: float, br: float, i: int, hot: Color, shell: Color, t: float) -> void:
	e.draw_set_transform(q, a)
	for s: float in [-1.0, 1.0]:  # fins down its sides
		var fin: float = br * (1.45 + 0.2 * sin(t * 9.0 + i * 0.9 + s))
		FoeKit.poly(e, [Vector2(br * 0.5, s * br * 0.75), Vector2(-br * 0.9, s * fin), Vector2(-br * 0.35, s * br * 0.7)], hot.darkened(0.25), 3.0)
	FoeKit.disc(e, Vector2.ZERO, br, hot, 4.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, [Vector2(br * 0.7, s * br * 0.12), Vector2(br * 0.6, s * br * 0.74), Vector2(0, s * br * 0.96),
			Vector2(-br * 0.7, s * br * 0.7), Vector2(-br * 0.5, s * br * 0.12), Vector2(0, s * br * 0.22)], shell, 3.0)


func _head(e: Enemy, hot: Color, shell: Color, t: float, k: float) -> void:
	var r: float = e.def.radius * k
	var a: float = e.state.get("look", 0.0)
	var open: float = 0.35 + 0.35 * e.tell + 0.06 * sin(t * 12.0)
	e.draw_set_transform(Vector2.ZERO, a)
	for s: float in [-1.0, 1.0]:  # horns swept back
		FoeKit.poly(e, [Vector2(r * 0.1, s * r * 0.8), Vector2(-r * 0.9, s * r * 1.25), Vector2(-r * 1.9, s * r * 1.3), Vector2(-r * 0.6, s * r * 0.6)], shell, 4.0)
	FoeKit.disc(e, Vector2.ZERO, r * 1.05, hot, 5.0)
	e.draw_circle(Vector2(r * 0.45, 0), r * 0.62, Color.BLACK)
	e.draw_circle(Vector2(r * 0.5, 0), r * 0.4 * (0.8 + 0.4 * e.tell), VIOLET.lerp(Color.WHITE, 0.3 + 0.6 * e.tell))
	for s: float in [-1.0, 1.0]:  # the plates over its brow, and two mandibles
		FoeKit.poly(e, [Vector2(r * 0.55, s * r * 0.55), Vector2(r * 0.1, s * r * 1.05), Vector2(-r * 0.8, s * r * 0.8), Vector2(-r * 0.7, s * r * 0.12), Vector2(-r * 0.1, s * r * 0.3)], shell, 4.0)
		e.draw_circle(Vector2(-r * 0.05, s * r * 0.62), r * 0.16, PALE)
		e.draw_circle(Vector2(0, s * r * 0.62), r * 0.07, FoeKit.INK)
		e.draw_set_transform(Vector2(r * 0.45, s * r * 0.75).rotated(a), a + s * open)
		FoeKit.poly(e, [Vector2(-r * 0.2, -s * r * 0.15), Vector2(r * 0.6, s * r * 0.15), Vector2(r * 1.25, -s * r * 0.35), Vector2(r * 0.5, -s * r * 0.2)], PALE, 4.0)
		e.draw_set_transform(Vector2.ZERO, a)
