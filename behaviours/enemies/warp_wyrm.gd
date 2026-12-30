@tool
class_name WarpWyrmBrain
extends BossBrain
## A huge black wyrm that swims through the warp. Any solid terrain will do for a way out, however thin: a hole
## tears open in it and the wyrm comes through, sweeps past you, on off the screen, round and back at you again,
## and in the end goes in at another hole; or it only rears up out of one, spits at you and sinks again. A dashed
## line shows the sweep that's coming. Only what's between the holes is there to hit, or to touch. In the open it
## goes behind terrain. Purple fire burns at the holes a while after.

@export_range(1, 90, 1) var segments: int = 40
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
@export_range(0, 4000, 10, "suffix:px/s") var leap_speed: float = 1150.0
## Times it sweeps past you before it goes in again; and below half health.
@export_range(1, 10, 1) var sweeps: int = 3
@export_range(1, 10, 1) var sweeps_angry: int = 4
## How far on it goes past you before it turns back.
@export_range(0, 4000, 10, "suffix:px") var beyond_min: float = 850.0
@export_range(0, 4000, 10, "suffix:px") var beyond_max: float = 1250.0
## Warp shots thrown up as it breaks through, and dripped on the way.
@export_range(0, 40, 1) var spray: int = 9
@export_range(0.02, 5, 0.01, "suffix:s") var drip_every: float = 0.22
@export_group("Rear up")
@export_range(0, 2000, 10, "suffix:px") var rear: float = 480.0
@export_range(0, 10, 0.1, "suffix:s") var rear_time: float = 3.6
@export_range(0.1, 5, 0.05, "suffix:s") var spit_every: float = 0.75
@export_range(1, 20, 1) var spit: int = 5

const VIOLET: Color = Color("#8a4dff")
const SHELL: Color = Color("#191022")
const PALE: Color = Color("#e6d4ff")


func attacks() -> Array[StringName]:
	return [&"leap", &"leap", &"rear"]


func draw_reach() -> float:
	return 5000.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if out(e) else 0.0


## Is its head out of the warp?
static func out(e: Enemy) -> bool:
	return e.state.get("head_out", false)


func start(e: Enemy, _combat: Combat) -> void:
	# Its holes, path and body are drawn where they are in the world, so its node isn't smoothed: draw() places
	# its body between ticks itself.
	e.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	e.state.was = PackedVector2Array()
	e.state.head_out = false


## In there it keeps near you.
func idle(e: Enemy, combat: Combat, delta: float) -> void:
	e.position.x = move_toward(e.position.x, combat.player.position.x, speed * delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	var room: Area = Area.current(e)
	var p: Vector2 = combat.player.position
	var from: Dictionary = way_in(room, p, near_min, near_max, Vector2.INF, 0.0) if room != null else {}
	if from.is_empty():
		go(e, &"rest", 0.4)
		return
	e.state.next = attack
	e.state.bend = 1.0 if randf() < 0.5 else -1.0
	e.state.reach_on = randf_range(beyond_min, beyond_max)
	e.state.from = from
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


## A smooth way from `a`, leaving along `ad`, to `b`, arriving along `bd`. The first point isn't in it.
static func curve(a: Vector2, ad: Vector2, b: Vector2, bd: Vector2, ha: float, hb: float) -> PackedVector2Array:
	var out_: PackedVector2Array = []
	var steps: int = clampi(ceili((a.distance_to(b) + ha + hb) / 45.0), 12, 90)
	for i: int in range(1, steps + 1):
		out_.append(a.bezier_interpolate(a + ad * ha, b - bd * hb, b, float(i) / steps))
	return out_


## One sweep: from `a` (going along `ad`) round through `p`, then on past it and off the screen, curling `bend`
## radians as it goes. `far`: how far on.
static func sweep(a: Vector2, ad: Vector2, p: Vector2, far: float, bend: float) -> PackedVector2Array:
	var d: float = a.distance_to(p)
	# It comes at you from where its curve has swung to by then, not straight from where it is.
	var at_you: Vector2 = (p - (a + ad * d * 0.6)).normalized() if p.distance_to(a + ad * d * 0.6) > 60.0 else ad
	var out_: PackedVector2Array = curve(a, ad, p, at_you, maxf(300.0, d * 0.75), maxf(200.0, d * 0.4))
	var end: Vector2 = p + at_you.rotated(bend * 0.5) * far
	out_.append_array(curve(p, at_you, end, at_you.rotated(bend), far * 0.4, far * 0.4))
	return out_


## Which way it's going at the end of a path.
static func heading(path: PackedVector2Array) -> Vector2:
	var n: int = path.size()
	return (path[n - 1] - path[n - 2]).normalized() if n > 1 else Vector2.UP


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
				e.state.path = PackedVector2Array([from.at])
				_plan_sweep(e, combat)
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
		e.state.long = INF  # (it has no way in yet)
		e.state.planned = length_of(e.state.path)
		e.state.sweeps = (sweeps_angry if angry(e) else sweeps) - 1
		go(e, &"leap", 60.0)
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
	e.state.was = body_of(e) if e.parts.size() == segments else pts  # (just out: nothing to come from)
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


## Its head, then its parts.
static func body_of(e: Enemy) -> PackedVector2Array:
	var out_: PackedVector2Array = [e.position]
	out_.append_array(e.parts)
	return out_


## Its body `f` of the way (0 to 1) from where it was a tick ago to where it is.
static func shown(e: Enemy, f: float) -> PackedVector2Array:
	var out_: PackedVector2Array = body_of(e)
	var was: PackedVector2Array = e.state.get("was", PackedVector2Array())
	if was.size() == out_.size():
		for i: int in out_.size():
			out_[i] = was[i].lerp(out_[i], f)
	return out_


## Adds a sweep past where you are to its path.
func _plan_sweep(e: Enemy, combat: Combat) -> void:
	var path: PackedVector2Array = e.state.path
	var ad: Vector2 = (e.state.from as Dictionary).n if path.size() < 2 else heading(path)
	path.append_array(sweep(path[-1], ad, combat.player.position, e.state.reach_on, e.state.bend * 1.5))
	e.state.path = path


## The end of its path is near: another sweep, or the way in.
func _plan(e: Enemy, combat: Combat) -> void:
	if e.state.sweeps > 0:
		e.state.sweeps -= 1
		e.state.bend = -e.state.bend if randf() < 0.6 else e.state.bend
		e.state.reach_on = randf_range(beyond_min, beyond_max)
		_plan_sweep(e, combat)
	else:
		var to: Dictionary = way_in(Area.current(e), combat.player.position, near_min, near_max * 1.3, (e.state.from as Dictionary).at, apart_min)
		if to.is_empty():
			to = e.state.from
		e.state.to = to
		var path: PackedVector2Array = e.state.path
		var d: float = path[-1].distance_to(to.at)
		path.append_array(curve(path[-1], heading(path), to.at, -(to.n as Vector2), maxf(300.0, d * 0.6), maxf(320.0, d * 0.45)))
		e.state.path = path
		e.state.long = length_of(path)
		_hole(e, to, 2.0)
	e.state.planned = length_of(e.state.path)


func _leap(e: Enemy, combat: Combat, delta: float) -> void:
	var gap: float = e.def.radius * spacing
	e.state.head = float(e.state.head) + leap_speed * (1.15 if angry(e) else 1.0) * delta
	if is_inf(e.state.long) and e.state.head > float(e.state.planned) - 500.0:
		_plan(e, combat)
	var long: float = e.state.long
	var solids: Solids = FoeKit.solids_of(e)
	var inside: bool = solids != null and solids.has_point_fast(e.position)
	if inside != e.state.get("inside", inside) and e.state.head > 200.0 and e.state.head < long - 200.0:  # through some terrain
		FoeKit.dirt(combat, e.position, Vector2.from_angle(e.state.look) * (-1.0 if inside else 1.0), 12, 1.4)
		combat.fx.sparks(e.position, VIOLET, 8, 1.3)
	e.state.inside = inside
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


func draw(e: Enemy, _col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("flames"):
		return true
	for h: Dictionary in e.state.holes:
		_draw_hole(e, h, t)
	if e.state.mode == &"warn":  # the way it'll come
		var path: PackedVector2Array = e.state.path
		_dashes(e, path, 0.0, 0.6 * e.tell)
	elif e.state.mode == &"leap":
		_dashes(e, e.state.path, float(e.state.head) + e.def.radius, 0.45)
	if e.state.has("ks") and not e.parts.is_empty():
		var plain: Color = e._tinted(e.def.color)
		var body: PackedVector2Array = shown(e, Engine.get_physics_interpolation_fraction())
		var head: Vector2 = body[0] - e.position
		for i: int in range(e.parts.size() - 1, -1, -1):
			var k: float = e.state.ks[i]
			if k > 0.05:
				var q: Vector2 = body[i + 1] - e.position
				var before: Vector2 = body[i] - e.position
				var a: float = (before - q).angle() if before.distance_to(q) > 1.0 else 0.0
				var lit: float = lit_of(e, i)
				_ring_of_it(e, q, a, size_of(e, i) * k, i, plain.lerp(Color.WHITE, lit), SHELL.lerp(Color.WHITE, lit), t)
		if e.state.k > 0.05:
			var lit: float = lit_of(e, -1)
			_head(e, head, plain.lerp(Color.WHITE, lit), SHELL.lerp(Color.WHITE, lit), t, e.state.k)
		e.draw_set_transform(Vector2.ZERO)
	(e.state.flames as FoeFlames).draw(e)
	return true


## How white part i is from a hit (-1: its head). It fills the screen, so a shot lights up only where it hit, and
## anything else all of it but faintly: the whole of it going white at every shot flickered.
static func lit_of(e: Enemy, i: int) -> float:
	if e.flash <= 0.0:
		return 0.0
	if e.flash_part == Enemy.FLASH_ALL:
		return 0.3
	return [1.0, 0.5][absi(e.flash_part - i)] if absi(e.flash_part - i) < 2 else 0.0


## The way ahead of it, from `from` px along its path.
func _dashes(e: Enemy, path: PackedVector2Array, from: float, alpha: float) -> void:
	var s: float = 0.0
	for i: int in range(1, path.size()):
		s += path[i].distance_to(path[i - 1])
		if s > from and i % 2 == 1:
			e.draw_line(path[i - 1] - e.position, path[i] - e.position, Color(VIOLET, alpha), 6.0)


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


func _head(e: Enemy, at: Vector2, hot: Color, shell: Color, t: float, k: float) -> void:
	var r: float = e.def.radius * k
	var a: float = e.state.get("look", 0.0)
	var open: float = 0.35 + 0.35 * e.tell + 0.06 * sin(t * 12.0)
	e.draw_set_transform(at, a)
	for s: float in [-1.0, 1.0]:  # horns swept back
		FoeKit.poly(e, [Vector2(r * 0.1, s * r * 0.8), Vector2(-r * 0.9, s * r * 1.25), Vector2(-r * 1.9, s * r * 1.3), Vector2(-r * 0.6, s * r * 0.6)], shell, 4.0)
	FoeKit.disc(e, Vector2.ZERO, r * 1.05, hot, 5.0)
	e.draw_circle(Vector2(r * 0.45, 0), r * 0.62, Color.BLACK)
	e.draw_circle(Vector2(r * 0.5, 0), r * 0.4 * (0.8 + 0.4 * e.tell), VIOLET.lerp(Color.WHITE, 0.3 + 0.6 * e.tell))
	for s: float in [-1.0, 1.0]:  # the plates over its brow, and two mandibles
		FoeKit.poly(e, [Vector2(r * 0.55, s * r * 0.55), Vector2(r * 0.1, s * r * 1.05), Vector2(-r * 0.8, s * r * 0.8), Vector2(-r * 0.7, s * r * 0.12), Vector2(-r * 0.1, s * r * 0.3)], shell, 4.0)
		e.draw_circle(Vector2(-r * 0.05, s * r * 0.62), r * 0.16, PALE)
		e.draw_circle(Vector2(0, s * r * 0.62), r * 0.07, FoeKit.INK)
		e.draw_set_transform(at + Vector2(r * 0.45, s * r * 0.75).rotated(a), a + s * open)
		FoeKit.poly(e, [Vector2(-r * 0.2, -s * r * 0.15), Vector2(r * 0.6, s * r * 0.15), Vector2(r * 1.25, -s * r * 0.35), Vector2(r * 0.5, -s * r * 0.2)], PALE, 4.0)
		e.draw_set_transform(at, a)
