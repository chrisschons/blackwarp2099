@tool
class_name FireWormBrain
extends BossBrain
## A huge worm of magma. It lives under the floor, where nothing reaches it. The ground breaks open where
## it's coming, it bursts out in a long arc over you, every part of it following the same path, and dives
## back in; or it only rears up, spits lava at you and sinks again. Where it breaks the floor, it burns.
## It's drawn behind the terrain, so it comes out of the ground instead of over it.

const BEHIND_TERRAIN: int = -61  # (a room's "0 play" layer is at -60)
@export_range(1, 60, 1) var segments: int = 22
## Between parts, as a share of its radius.
@export_range(0.2, 3, 0.05) var spacing: float = 0.95
@export_range(0, 5, 0.05, "suffix:s") var warn: float = 1.1
@export var shot: ProjectileDef
@export_group("Leap")
## How far over you its leap tops out, and its fastest start.
@export_range(0, 2000, 10, "suffix:px") var over: float = 160.0
@export_range(0, 4000, 10, "suffix:px/s") var leap_max: float = 1950.0
@export_range(0, 3000, 10, "suffix:px/s²") var fall: float = 900.0
## In the air it bends toward you.
@export_range(0, 3000, 10, "suffix:px/s²") var steer: float = 420.0
## Lava thrown up as it breaks the floor, and dripped on the way.
@export_range(0, 40, 1) var spray: int = 9
@export_range(0.02, 5, 0.01, "suffix:s") var drip_every: float = 0.2
@export_group("Rear up")
## How high it stands at least; it comes nearer your height than that, up to a bit over twice this.
@export_range(0, 2000, 10, "suffix:px") var rear: float = 460.0
@export_range(0, 10, 0.1, "suffix:s") var rear_time: float = 3.6
@export_range(0.1, 5, 0.05, "suffix:s") var spit_every: float = 0.75
@export_range(1, 20, 1) var spit: int = 5
@export_group("Fire on the floor")
@export_range(0, 20, 0.1, "suffix:s") var burn_time: float = 3.2
@export_range(0, 500, 5, "suffix:px") var burn_width: float = 130.0


func attacks() -> Array[StringName]:
	return [&"leap", &"leap", &"rear"]


func draw_reach() -> float:
	return 2600.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if out(e) else 0.0


static func out(e: Enemy) -> bool:
	return e.state.get("mode", &"") in [&"leap", &"rear"]


func start(e: Enemy, _combat: Combat) -> void:
	e.z_index = BEHIND_TERRAIN
	e.state.fires = []
	_bury(e)


## Deep under the floor: no body to hit or to touch.
func _bury(e: Enemy) -> void:
	var room: Area = Area.current(e)
	if room != null:
		e.position.y = room.size.y + 700.0
	e.vel = Vector2.ZERO
	e.parts = []
	e.part_radius = []


## Under there it keeps below you.
func idle(e: Enemy, combat: Combat, delta: float) -> void:
	e.position.x = move_toward(e.position.x, combat.player.position.x, speed * delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	var x: float = combat.player.position.x
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var at: Vector2 = Vector2.INF
	for i: int in 12:
		at = floor_at(e, x + side * (randf_range(420.0, 620.0) if attack == &"leap" else randf_range(320.0, 520.0)))
		if at != Vector2.INF:
			break
		side = -side
	if at == Vector2.INF:
		go(e, &"rest", 0.4)
		return
	e.state.next = attack
	e.state.hole = at
	e.position.x = at.x
	go(e, &"warn", warn * (rage if angry(e) else 1.0))


## The top of the room's floor at x (INF: no floor there, or it's by a wall).
static func floor_at(e: Enemy, x: float) -> Vector2:
	var room: Area = Area.current(e)
	if room == null or x < 200.0 or x > room.size.x - 200.0:
		return Vector2.INF
	var y: float = room.size.y - 4.0
	if not room.solids.has_point_fast(Vector2(x, y)):
		return Vector2.INF
	while y > room.size.y * 0.4:
		y -= 8.0
		if not room.solids.has_point_fast(Vector2(x, y)):
			return Vector2(x, y + 4.0)
	return Vector2.INF


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	match mode:
		&"warn":
			var full: float = warn * (rage if angry(e) else 1.0)
			e.tell = clampf(1.0 - e.state.t / full, 0.001, 1.0)
			if randf() < delta * 14.0:
				combat.fx.sparks((e.state.hole as Vector2) + Vector2(randf_range(-60, 60), -8), Color("#ffb03c"), 3, 0.8)
			if e.state.t <= 0.0:
				e.tell = 0.0
				_break_out(e, combat)
		&"leap":
			_leap(e, combat, delta)
		&"rear":
			_rear(e, combat, delta)


func _break_out(e: Enemy, combat: Combat) -> void:
	var hole: Vector2 = e.state.hole
	e.position = hole + Vector2(0, e.def.radius)
	e.state.drip = 0.4
	e.state.dived = false
	if e.state.next == &"leap":
		var to: float = combat.player.position.x - hole.x
		var up: float = clampf(sqrt(2.0 * fall * maxf(0.0, hole.y - combat.player.position.y + over)), 1000.0, leap_max)
		e.vel = Vector2(clampf(to * fall / up, -620.0, 620.0), -up)  # (its top is where you are)
		var trail: PackedVector2Array = []  # where its head has been, the oldest first
		var back: Vector2 = -e.vel.normalized()
		for i: int in range(segments + 2, -1, -1):
			trail.append(e.position + back * i * e.def.radius * spacing)
		e.state.trail = trail
		go(e, &"leap", 8.0)
	else:
		e.state.spit = 0.9
		e.state.high = clampf((hole.y - combat.player.position.y) * 0.85, rear, rear * 2.2)
		go(e, &"rear", rear_time)
	_radii(e)
	_burst(e, combat, hole)


## Out of the floor, or into it: lava, chips, fire left there.
func _burst(e: Enemy, combat: Combat, at: Vector2) -> void:
	FoeKit.fan(e, shot, spray, 1.9, 620.0, Vector2.UP, at + Vector2(0, -20) - e.position)
	(e.state.fires as Array).append({ "at": at, "t": burn_time })
	FoeKit.dirt(combat, at + Vector2(0, -6), Vector2.UP, 24, 2.0)
	combat.fx.sparks(at + Vector2(0, -10), Color("#ffb03c"), 16, 1.6)
	combat.add_shake(8.0)
	Sfx.play(&"beast_shockwave", at)


func _radii(e: Enemy) -> void:
	var pts: PackedVector2Array = []
	pts.resize(segments)
	pts.fill(e.position)
	e.parts = pts
	var radii: PackedFloat32Array = []
	radii.resize(segments)
	e.part_radius = radii


## How big part i is drawn.
func size_of(e: Enemy, i: int) -> float:
	return e.def.radius * lerpf(0.95, 0.42, pow(float(i) / maxf(1.0, segments - 1), 1.6))


## A part in the ground can't be hit or touched.
func _reachable(e: Enemy) -> bool:
	var room: Area = Area.current(e)
	var any: bool = false
	var radii: PackedFloat32Array = e.part_radius
	for i: int in e.parts.size():
		var p: Vector2 = e.parts[i]
		var under: bool = room != null and (p.y > room.size.y or room.solids.has_point_fast(p))
		radii[i] = 0.0 if under else size_of(e, i)
		any = any or not under
	e.part_radius = radii
	return any


func _leap(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.dived:
		e.vel.x = clampf(e.vel.x + signf(to.x) * steer * delta, -760.0, 760.0)
	e.vel.y = minf(e.vel.y + fall * delta, 1500.0)
	e.position += e.vel * delta
	var trail: PackedVector2Array = e.state.trail
	if trail[-1].distance_to(e.position) > 10.0:
		trail.append(e.position)
	e.parts = along(trail, e.position, segments, e.def.radius * spacing)
	if trail.size() > 700:
		trail = trail.slice(200)
	e.state.trail = trail
	var any: bool = _reachable(e)
	e.state.drip -= delta
	if e.state.drip <= 0.0:
		e.state.drip = drip_every * (rage if angry(e) else 1.0)
		var i: int = randi() % segments
		if e.part_radius[i] > 0.0:
			e.shoot(shot, Vector2(randf_range(-120, 120), -140), e.parts[i] - e.position)
	if not e.state.dived and e.vel.y > 0.0:
		var hole: Vector2 = floor_at(e, e.position.x)
		var floor_: float = hole.y if hole != Vector2.INF else Area.current(e).size.y
		if e.position.y > floor_:
			e.state.dived = true
			if hole != Vector2.INF:
				_burst(e, combat, hole)
	if e.state.dived and not any or e.state.t <= 0.0:
		_bury(e)
		rest(e)


## The points `gap` apart going back along `trail` (oldest first) from `head`.
static func along(trail: PackedVector2Array, head: Vector2, count: int, gap: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	var from: Vector2 = head
	var need: float = gap
	var i: int = trail.size() - 1
	while out.size() < count and i >= 0:
		var d: float = from.distance_to(trail[i])
		if d < need:
			need -= d
			from = trail[i]
			i -= 1
			continue
		from = from.move_toward(trail[i], need)
		out.append(from)
		need = gap
	while out.size() < count:
		out.append(from)
	return out


func _rear(e: Enemy, combat: Combat, delta: float) -> void:
	var hole: Vector2 = e.state.hole
	var gone: float = rear_time - float(e.state.t)
	var k: float = smoothstep(0.0, 0.5, gone) * smoothstep(0.0, 0.6, e.state.t)
	var side: float = signf(combat.player.position.x - hole.x)
	e.state.lean = lerpf(e.state.get("lean", 0.0), side * 90.0, minf(1.0, delta * 3.0))
	e.position = hole + Vector2((float(e.state.lean) + sin(e.clock * 2.4) * 40.0) * k, e.def.radius - k * (float(e.state.high) + e.def.radius))
	var pts: PackedVector2Array = e.parts
	var gap: float = e.def.radius * spacing
	for i: int in segments:  # a column, bent over toward you at the top
		var bend: float = pow(maxf(0.0, 1.0 - (i + 1) * gap / float(e.state.high)), 2.0)
		pts[i] = Vector2(hole.x + (e.position.x - hole.x) * bend, e.position.y + (i + 1) * gap)
	e.parts = pts
	_reachable(e)
	e.vel = Vector2.ZERO
	e.state.spit -= delta
	e.tell = clampf(1.0 - e.state.spit / 0.4, 0.0, 1.0) if e.state.t > 0.7 else 0.0
	if e.state.spit <= 0.0 and e.state.t > 0.7:
		e.state.spit = spit_every * (rage if angry(e) else 1.0)
		# Lobbed so the middle one comes down on you.
		var from: Vector2 = Vector2.from_angle(_look(e, combat.player.position)) * e.def.radius
		var to: Vector2 = combat.player.position - e.position - from
		var time: float = clampf(to.length() / 620.0, 0.5, 1.4)
		var v: Vector2 = to / time - Vector2(0, 0.5 * shot.gravity * time) if shot != null else Vector2.ZERO
		for i: int in spit:
			e.shoot(shot, v.rotated((i - (spit - 1) * 0.5) * 0.13) * randf_range(0.95, 1.05), from)
	if e.state.t <= 0.0:
		_bury(e)
		rest(e)


## Which way its mouth points.
func _look(e: Enemy, player: Vector2) -> float:
	return (player - e.position).angle() if e.state.mode == &"rear" else e.vel.angle()


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var fires: Array = e.state.fires
	for f: Dictionary in fires:
		f.t -= delta
		var to: Vector2 = combat.player.position - (f.at as Vector2)
		if f.t > 0.25 and f.t < burn_time - 0.25 and absf(to.x) < burn_width * 0.5 + 6.0 and to.y > -75.0 and to.y < 20.0:
			combat.hurt_player(Vector2.UP)
	e.state.fires = fires.filter(func(f: Dictionary) -> bool: return f.t > 0.0)


func died(e: Enemy, combat: Combat) -> void:
	for i: int in e.parts.size():
		if e.part_radius[i] > 0.0:
			combat.fx.ring(e.parts[i], e.part_radius[i] * 1.4, Color("#ff7a2e"))
			combat.fx.sparks(e.parts[i], Color("#ffb03c"), 6, 1.4)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("fires"):
		return true
	for f: Dictionary in e.state.fires:
		var k: float = minf(1.0, minf(f.t * 2.0, (burn_time - f.t) * 4.0))
		_flames(e, (f.at as Vector2) - e.position, burn_width, 80.0 * k, t)
	if e.state.mode == &"warn":
		var at: Vector2 = (e.state.hole as Vector2) - e.position
		_flames(e, at, burn_width * (0.4 + e.tell), 40.0 + 70.0 * e.tell, t)
		e.draw_line(at, at + Vector2(0, -600.0 - 800.0 * e.tell), Color(e.def.color, 0.5 * e.tell), 10.0)
	if not out(e):
		return true
	var hurt: bool = e.flash > 0.0
	var crust: Color = Color.WHITE if hurt else Color("#4a2430")
	var hot: Color = Color.WHITE if hurt else col
	for i: int in range(e.parts.size() - 1, -1, -1):
		var q: Vector2 = e.parts[i] - e.position
		var before: Vector2 = e.parts[i - 1] - e.position if i > 0 else Vector2.ZERO
		_ring_of_it(e, q, (before - q).angle(), size_of(e, i), i, hot, crust, t)
	_head(e, hot, crust, t)
	e.draw_set_transform(Vector2.ZERO)
	return true


## One part: molten, under two plates of crust with a glowing seam between them.
func _ring_of_it(e: Enemy, q: Vector2, a: float, br: float, i: int, hot: Color, crust: Color, t: float) -> void:
	e.draw_set_transform(q, a)
	for s: float in [-1.0, 1.0]:  # licks of fire along its sides
		var lick: float = br * (1.35 + 0.28 * sin(t * 15.0 + i * 1.9 + s))
		FoeKit.poly(e, [Vector2(br * 0.5, s * br * 0.75), Vector2(-br * 0.7, s * lick), Vector2(-br * 0.35, s * br * 0.75)], Color("#ffb03c"), 3.0)
	FoeKit.disc(e, Vector2.ZERO, br, hot, 4.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, [Vector2(br * 0.6, s * br * 0.2), Vector2(br * 0.55, s * br * 0.72), Vector2(0, s * br * 0.94),
			Vector2(-br * 0.6, s * br * 0.7), Vector2(-br * 0.45, s * br * 0.2), Vector2(0, s * br * 0.32)], crust, 3.0)


func _head(e: Enemy, hot: Color, crust: Color, t: float) -> void:
	var r: float = e.def.radius
	var a: float = _look(e, Combat.current.player.position if Combat.current != null else e.position + Vector2.UP)
	var open: float = 0.35 + 0.35 * e.tell + 0.06 * sin(t * 12.0)
	e.draw_set_transform(Vector2.ZERO, a)
	for s: float in [-1.0, 1.0]:  # spikes swept back
		FoeKit.poly(e, [Vector2(0, s * r * 0.8), Vector2(-r * 1.5, s * r * 1.5), Vector2(-r * 0.6, s * r * 0.6)], crust, 4.0)
	FoeKit.disc(e, Vector2.ZERO, r * 1.05, hot, 5.0)
	e.draw_circle(Vector2(r * 0.45, 0), r * 0.62, FoeKit.INK)
	e.draw_circle(Vector2(r * 0.5, 0), r * 0.42 * (0.8 + 0.4 * e.tell), Color("#ffe08a"))
	for s: float in [-1.0, 1.0]:  # the plates over its brow, and two mandibles
		FoeKit.poly(e, [Vector2(r * 0.55, s * r * 0.55), Vector2(r * 0.1, s * r * 1.05), Vector2(-r * 0.8, s * r * 0.8), Vector2(-r * 0.7, s * r * 0.12), Vector2(-r * 0.1, s * r * 0.3)], crust, 4.0)
		e.draw_circle(Vector2(-r * 0.05, s * r * 0.62), r * 0.14, Color("#ffe08a"))
		e.draw_set_transform(Vector2(r * 0.45, s * r * 0.75).rotated(a), a + s * open)
		FoeKit.poly(e, [Vector2(-r * 0.2, -s * r * 0.15), Vector2(r * 0.6, s * r * 0.15), Vector2(r * 1.25, -s * r * 0.35), Vector2(r * 0.5, -s * r * 0.2)], FoeKit.CREAM, 4.0)
		e.draw_set_transform(Vector2.ZERO, a)


## Fire standing on the floor at p.
static func _flames(e: Enemy, p: Vector2, width: float, height: float, t: float) -> void:
	if height < 4.0:
		return
	for layer: Array in [[1.0, FoeKit.INK, 6.0], [1.0, Color("#ff5a1f"), 0.0], [0.62, Color("#ffd24a"), 0.0]]:
		for i: int in 5:
			var x: float = (i - 2) * width * 0.2
			var h: float = height * layer[0] * (0.7 + 0.3 * sin(t * 13.0 + i * 2.1)) * (1.0 - absf(i - 2) * 0.16) + layer[2]
			var w: float = width * 0.15 * layer[0] + layer[2]
			e.draw_colored_polygon([p + Vector2(x - w, 10), p + Vector2(x - w * 0.5, -h * 0.5), p + Vector2(x + sin(t * 9.0 + i) * 6.0, -h), p + Vector2(x + w * 0.6, -h * 0.45), p + Vector2(x + w, 10)], layer[1])
