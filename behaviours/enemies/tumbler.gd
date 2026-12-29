@tool
class_name TumblerBrain
extends EnemyBrain
## A spiked wheel on springs: half Roller, half Hopper. It rolls round the outline of the terrain,
## walls and ceilings too; near you it squats, leaps right at where you are, fires a few shots at the
## top of the leap, and rolls on at speed from wherever it lands.

@export_range(0, 2000, 10, "suffix:px") var near: float = 800.0
@export_range(0, 10, 0.1, "suffix:s") var every: float = 1.8
@export_range(0, 3, 0.05, "suffix:s") var squat: float = 0.6
@export_range(0, 3000, 10, "suffix:px/s²") var gravity: float = 1300.0
## How fast it crosses to you (the leap's time is the distance over this).
@export_range(50, 3000, 10, "suffix:px/s") var leap_speed: float = 720.0
@export_group("Landing")
@export_range(0, 3000, 10, "suffix:px/s") var rush_speed: float = 560.0
@export_range(0, 5, 0.05, "suffix:s") var rush_time: float = 0.6
@export_group("Shots")
@export var shot: ProjectileDef
@export_range(0, 12, 1) var shots: int = 3
@export_range(0, 3, 0.05, "suffix:rad") var spread: float = 0.7
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 330.0


func moves_itself() -> bool:
	return true


## The speed to leave with to be `to` away after `time`, falling at `g`.
static func leap(to: Vector2, time: float, g: float) -> Vector2:
	return to / time - Vector2(0, 0.5 * g * time)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	if e.state.get("air", false) or not e.state.has("at"):
		_fly(e, combat, solids, delta)
	else:
		_roll(e, combat, solids, delta)


func _roll(e: Enemy, combat: Combat, solids: Solids, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var rush: float = e.state.get("rush", 0.0)
	var v: float = speed
	e.tell = 0.0
	e.vel = Vector2.ZERO
	if rush > 0.0:
		e.state.rush = rush - delta
		v = rush_speed
	elif to.length() > near or e.confused():
		e.fire = maxf(e.fire, squat + 0.2)
	else:
		e.fire -= delta
		if e.fire < squat:
			var out: Vector2 = _leap_at(to)
			if out.normalized().dot(solids.edge_point(e.state.at).normal) < 0.1:  # it would leap into the terrain
				e.fire = squat
				v = rush_speed * 0.6  # (hurries round to where it can)
			else:
				e.tell = 1.0 - maxf(0.0, e.fire) / squat
				v = 0.0
				if e.fire <= 0.0:
					e.fire = every
					e.tell = 0.0
					e.vel = out
					e.state.air = true
					e.state.up = 0.0
					e.state.apex = clampf(-out.y / gravity, 0.12, _time(to) * 0.6)
					e.state.fired = false
					e.position += solids.edge_point(e.state.at).normal * 10.0
					Sfx.play(&"release", e.position)
					return
	var q: Dictionary = solids.edge_point(e.state.at)
	if v > 0.0:
		var before: Dictionary = (e.state.at as Dictionary).duplicate()
		solids.crawl(e.state.at, v * delta, e.state.way)
		q = solids.edge_point(e.state.at)
		if solids.has_point_fast(q.point + q.normal * 6.0) or not _inside(e, q.point):  # a dead end: turns back
			e.state.at = before
			e.state.way = -e.state.way
			q = solids.edge_point(before)
	e.state.normal = q.normal
	e.state.spin = float(e.state.get("spin", 0.0)) + v * delta / e.def.radius * e.state.way
	var want: Vector2 = q.point + q.normal * e.def.radius * (1.0 - 0.3 * e.tell)
	e.position = e.position.lerp(want, 1.0 - exp(-delta * 25.0)) if e.position.distance_to(want) < 120.0 else want


func _time(to: Vector2) -> float:
	return clampf(to.length() / leap_speed, 0.4, 1.1)


func _leap_at(to: Vector2) -> Vector2:
	return leap(to, _time(to), gravity)


func _fly(e: Enemy, combat: Combat, solids: Solids, delta: float) -> void:
	var up: float = float(e.state.get("up", 0.0)) + delta
	e.state.up = up
	e.tell = 0.0
	e.vel.y = minf(e.vel.y + gravity * delta, 1100.0)
	e.state.spin = float(e.state.get("spin", 0.0)) + signf(e.vel.x + 0.01) * 16.0 * delta
	if not e.state.get("fired", true) and up >= float(e.state.apex):
		e.state.fired = true
		var to: Vector2 = combat.player.position - e.position
		if not e.confused():
			FoeKit.fan(e, shot, shots, spread, shot_speed, to.normalized())
	var next: Vector2 = e.position + e.vel * delta
	var land: bool = solids.has_point_fast(next + e.vel.normalized() * e.def.radius) or solids.has_point_fast(next)
	if not land:
		e.position = next
	FoeKit.keep_in(e, e.def.radius)
	if not land and up < 4.0:
		return
	var at: Dictionary = solids.nearest_edge(e.position, 900.0 if up >= 4.0 else 160.0)
	if at.is_empty():
		return
	e.state.at = at
	e.state.air = false
	e.state.way = 1
	var best: float = INF
	for way: int in [1, -1]:  # it rolls on whichever way brings it nearer you
		var a: Dictionary = at.duplicate()
		solids.crawl(a, 80.0, way)
		var d: float = combat.player.position.distance_to(solids.edge_point(a).point)
		if d < best:
			best = d
			e.state.way = way
	e.state.rush = rush_time
	e.vel = Vector2.ZERO
	e.fire = every


func _inside(e: Enemy, p: Vector2) -> bool:
	var room: Area = Area.current(e)
	return room == null or Rect2(Vector2.ZERO, room.size).grow(-10.0).has_point(p)


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	var air: bool = e.state.get("air", false)
	var n: Vector2 = e.state.get("normal", Vector2.UP)
	if air and e.vel.length() > 1.0:
		n = e.vel.normalized()
	var squash: float = 1.0 - 0.35 * e.tell if not air else 1.12
	var turn: float = n.angle() + PI / 2.0
	if air or e.tell > 0.0:  # its springs: folded under it as it squats, trailing as it flies
		e.draw_set_transform(Vector2.ZERO, turn)
		var down: float = r * (2.1 if air else 1.15)
		for s: float in [-1.0, 1.0]:
			var leg: PackedVector2Array = []
			for i: int in 7:
				leg.append(Vector2(s * r * 0.55 + (r * 0.22 if i % 2 == 0 else -r * 0.22), lerpf(r * 0.4, down, i / 6.0)))
			e.draw_polyline(leg, FoeKit.INK, 8.0)
			e.draw_polyline(leg, FoeKit.CREAM, 3.5)
			FoeKit.poly(e, [Vector2(s * r * 0.55 - r * 0.4, down + 5.0), Vector2(s * r * 0.55 - r * 0.25, down - 5.0),
				Vector2(s * r * 0.55 + r * 0.25, down - 5.0), Vector2(s * r * 0.55 + r * 0.4, down + 5.0)], col.darkened(0.35), 3.0)
	e.draw_set_transform_matrix(Transform2D(turn, Vector2.ZERO) * Transform2D(0.0, Vector2(1.0 / squash, squash), 0.0, Vector2.ZERO)
		* Transform2D(float(e.state.get("spin", 0.0)) - turn, Vector2.ZERO))
	var wheel: PackedVector2Array = []
	for i: int in 16:  # hooked spikes
		wheel.append(Vector2.from_angle(TAU * (i + (0.35 if i % 2 == 0 else 0.0)) / 16.0) * r * (1.3 if i % 2 == 0 else 0.92))
	FoeKit.poly(e, wheel, FoeKit.CREAM.darkened(0.15), 3.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.85, FoeKit.blink(col, e.tell), 3.0)
	for i: int in 3:
		var d: Vector2 = Vector2.from_angle(TAU * i / 3.0)
		e.draw_line(d * r * 0.5, d * r * 0.82, FoeKit.INK, 5.0)
	e.draw_set_transform(Vector2.ZERO)
	var look: Vector2 = (Combat.current.player.position - e.position).normalized() if Combat.current != null else Vector2.RIGHT
	for s: float in [-1.0, 1.0]:  # the Hopper's two eyes
		FoeKit.eye(e, Vector2(s * r * 0.3, -r * 0.05), r * 0.25, look)
	return true
