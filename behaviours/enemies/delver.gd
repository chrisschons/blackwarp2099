@tool
class_name DelverBrain
extends EnemyBrain
## A bulb rooted on the terrain, walls and ceilings too, creeping toward you. It digs its tentacles in;
## the ground nearest you cracks, and there they burst out at where you were. With no ground near you,
## they come at you straight from it.

@export_range(1, 6, 1) var arms: int = 3
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.6
## The cracks show this long before they burst.
@export_range(0, 5, 0.05, "suffix:s") var crack: float = 0.75
@export_group("Tentacles")
## How far out they come, and so how near you the ground has to be.
@export_range(50, 2000, 10, "suffix:px") var reach: float = 520.0
## Along the ground between them.
@export_range(0, 1000, 10, "suffix:px") var gap: float = 190.0
@export_range(0.02, 2, 0.01, "suffix:s") var out: float = 0.14
@export_range(0, 5, 0.05, "suffix:s") var hold: float = 0.45
@export_range(0.02, 2, 0.01, "suffix:s") var back: float = 0.35
@export_range(1, 100, 1, "suffix:px") var width: float = 17.0
## The most they lean from straight out of the ground.
@export_range(0, 1.5, 0.05, "suffix:rad") var lean: float = 1.0
const POINTS: int = 12


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return sight + reach


## How far out a tentacle is (0 → 1), `t` after it burst.
func shown(t: float) -> float:
	if t < out:
		return t / out
	return 1.0 - clampf((t - out - hold) / back, 0.0, 1.0)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	if not e.state.has("at"):
		var at: Dictionary = solids.nearest_edge(e.position, 900.0)
		if at.is_empty():
			return
		e.state.at = at
		e.state.way = 1
		var up: Vector2 = solids.edge_point(at).normal
		var own: Array[FoeArm] = []
		for i: int in arms:
			own.append(FoeArm.new(e.position, up, e.def.radius * 3.4, 8, e.def.radius * 0.3, 4.0))
		e.state.arms = own
		e.state.dig = 0.0
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight and not e.confused()
	var busy: bool = e.state.has("spots")
	e.tell = 0.0
	if busy:
		_burst(e, combat, delta)
	else:
		e.fire -= delta if near or e.fire < wind_up else 0.0
		if e.fire < wind_up:
			e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
			if e.fire <= 0.0:
				e.fire = every
				e.tell = 0.0
				_dig(e, combat, solids)
	e.state.dig = move_toward(e.state.dig, 1.0 if busy or e.tell > 0.3 else 0.0, delta * 4.0)
	if not busy and e.tell <= 0.0 and near:
		_creep(e, solids, to, delta)
	var q: Dictionary = solids.edge_point(e.state.at)
	e.state.normal = q.normal
	e.position = q.point + q.normal * e.def.radius * 0.75
	_wave(e, q, to, delta)


## Along the surface, whichever way brings it nearer you.
func _creep(e: Enemy, solids: Solids, to: Vector2, delta: float) -> void:
	e.state.turn = float(e.state.get("turn", 0.0)) - delta
	if e.state.turn <= 0.0:
		e.state.turn = 0.8
		var a: Dictionary = (e.state.at as Dictionary).duplicate()
		var b: Dictionary = a.duplicate()
		solids.crawl(a, 40.0, 1)
		solids.crawl(b, 40.0, -1)
		var goal: Vector2 = e.position + to
		e.state.way = 1 if goal.distance_to(solids.edge_point(a).point) < goal.distance_to(solids.edge_point(b).point) else -1
	var next: Dictionary = (e.state.at as Dictionary).duplicate()
	solids.crawl(next, speed * delta, e.state.way)
	var q: Dictionary = solids.edge_point(next)
	var room: Area = Area.current(e)
	if not solids.has_point_fast(q.point + q.normal * 8.0) and (room == null or Rect2(Vector2.ZERO, room.size).grow(-10.0).has_point(q.point)):
		e.state.at = next


## Its own tentacles: swaying, or dug into the ground on either side of it.
func _wave(e: Enemy, q: Dictionary, to: Vector2, delta: float) -> void:
	var n: Vector2 = q.normal
	var parts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in (e.state.arms as Array).size():
		var arm: FoeArm = e.state.arms[i]
		var s: float = (i - (arms - 1) * 0.5) / maxf(1.0, (arms - 1) * 0.5)
		if s == 0.0:
			s = 0.25
		var idle: Vector2 = (n.rotated(s * 0.8 + sin(e.clock * 2.0 + i * 1.7) * 0.35) + to.normalized() * 0.35).normalized()
		var dug: Vector2 = n.orthogonal() * -s * arm.length * 0.5 - n * e.def.radius * 1.3
		var goal: Vector2 = (idle * arm.length * 0.85).lerp(dug, e.state.dig)
		arm.reach(e.position + n * e.def.radius * 0.3, n.rotated(s * 0.7), e.position + goal, 9.0, delta)
		arm.add_parts(parts, radii, 2)
	e.parts = parts
	e.part_radius = radii


## Picks where they come up: the ground nearest you and either side of it, or itself.
func _dig(e: Enemy, combat: Combat, solids: Solids) -> void:
	var p: Vector2 = combat.player.position
	var spots: Array[Dictionary] = []
	var mid: Dictionary = solids.nearest_edge(p, reach * 0.9)
	if not mid.is_empty():
		for i: int in arms:
			var at: Dictionary = mid.duplicate()
			var off: float = (i - (arms - 1) * 0.5) * gap
			solids.crawl(at, absf(off), 1 if off >= 0.0 else -1)
			var q: Dictionary = solids.edge_point(at)
			if not solids.has_point_fast(q.point + q.normal * 10.0):  # (not where another shape covers it)
				spots.append(_spot(q.point, q.normal, p))
	elif p.distance_to(e.position) < reach:
		var n: Vector2 = e.state.normal
		spots.append(_spot(e.position + n * e.def.radius * 0.3, (p - e.position).normalized(), p))
	if spots.is_empty():
		return
	e.state.spots = spots
	e.state.t = -crack
	Sfx.play(&"enemy_tell", spots[0].at)


func _spot(at: Vector2, n: Vector2, p: Vector2) -> Dictionary:
	var a: float = clampf(n.angle_to(p - at), -lean, lean)
	return { "at": at, "n": n, "dir": n.rotated(a), "seed": randf() * TAU }


func _burst(e: Enemy, combat: Combat, delta: float) -> void:
	var was: float = e.state.t
	e.state.t = was + delta
	var t: float = e.state.t
	if was < 0.0 and t >= 0.0:
		Sfx.play(&"release", e.state.spots[0].at)
		combat.add_shake(5.0)
	if t < 0.0:
		return
	if t > out + hold + back:
		e.state.erase("spots")
		return
	for s: Dictionary in e.state.spots:
		if FoeArm.on_line(line_of(s, shown(t), t), width, 5.0, combat.player.position, combat.player.radius() * 0.6):
			combat.hurt_player(s.dir)
			return


## A burst tentacle's shape, `k` of the way out.
func line_of(s: Dictionary, k: float, t: float) -> PackedVector2Array:
	var line: PackedVector2Array = []
	var side: Vector2 = (s.dir as Vector2).orthogonal()
	for i: int in POINTS + 1:
		var u: float = float(i) / POINTS
		line.append(s.at + (s.dir as Vector2) * reach * k * u + side * sin(u * 7.0 - t * 14.0 + s.seed) * 16.0 * u * k)
	return line


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var n: Vector2 = e.state.get("normal", Vector2.UP)
	var hot: Color = FoeKit.blink(col, e.tell)
	for i: int in (e.state.get("arms", []) as Array).size():
		var arm: FoeArm = e.state.arms[i]
		FoeArm.draw(e, arm.shape(e), arm.r0, arm.r1, hot, 1.0 if i % 2 == 0 else -1.0)
	e.draw_set_transform(Vector2.ZERO, n.angle() + PI / 2.0)
	for s: float in [-1.0, 1.0]:  # roots gripping the ground
		FoeKit.poly(e, [Vector2(s * r * 0.4, r * 0.1), Vector2(s * r * 1.5, r * 0.8), Vector2(s * r * 0.3, r * 0.85)], col.darkened(0.45), 3.0)
	var bulb: PackedVector2Array = []
	var pulse: float = 1.0 + 0.05 * sin(t * 4.0) + 0.12 * e.tell
	for i: int in 16:
		var a: float = TAU * i / 16.0
		bulb.append(Vector2(cos(a) * r * 0.95 * pulse, sin(a) * r * (0.95 if sin(a) > 0.0 else 1.25) / pulse))
	FoeKit.poly(e, bulb, hot, 4.0)
	for i: int in 3:  # its petals' seams
		var x: float = (i - 1) * r * 0.45
		e.draw_polyline([Vector2(x * 0.3, -r * 1.1), Vector2(x * 1.2, -r * 0.65), Vector2(x * 1.35, -r * 0.35)], FoeKit.INK, 3.0)
	e.draw_set_transform(Vector2.ZERO)
	var look: Vector2 = (Combat.current.player.position - e.position).normalized() if Combat.current != null else n
	FoeKit.eye(e, -n * r * 0.05, r * 0.42, look)
	if e.state.has("spots"):
		_draw_spots(e, col)
	return true


func _draw_spots(e: Enemy, col: Color) -> void:
	var t: float = e.state.t
	for s: Dictionary in e.state.spots:
		var at: Vector2 = (s.at as Vector2) - e.position
		var n: Vector2 = s.n
		var along: Vector2 = n.orthogonal()
		if t < 0.0:  # the ground cracks and bulges
			var k: float = 1.0 + t / maxf(crack, 0.01)
			var jump: float = sin(t * 60.0) * 2.0 * k
			FoeKit.poly(e, [at - along * 46.0, at - along * 20.0 + n * (6.0 + 14.0 * k + jump), at + n * (10.0 + 22.0 * k),
				at + along * 20.0 + n * (6.0 + 14.0 * k - jump), at + along * 46.0], FoeKit.blink(e.def.color.darkened(0.3), k), 3.0)
			for line: Array in [[FoeKit.INK, 7.0], [e.def.color, 3.0]]:
				e.draw_line(at + n * 20.0, at + (s.dir as Vector2) * reach, Color(line[0], 0.2 + 0.6 * k), line[1])
			continue
		var line: PackedVector2Array = Transform2D(0.0, -e.position) * line_of(s, maxf(0.02, shown(t)), t)
		line[0] = line[0].lerp(line[1], minf(1.0, width / maxf(1.0, line[0].distance_to(line[1]))))  # (its round end stays out of the ground)
		FoeArm.draw(e, line, width, 5.0, col, 1.0 if s.seed > PI else -1.0)
		FoeKit.poly(e, [at - along * 44.0, at - along * 26.0 + n * 22.0, at + n * 10.0, at + along * 26.0 + n * 22.0, at + along * 44.0], col.darkened(0.45), 3.0)
