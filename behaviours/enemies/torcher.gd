@tool
class_name TorcherBrain
extends EnemyBrain
## A flamethrower with a tank on its back. It circles you spraying a long jet of loose flames that trail
## behind its aim, swell and drift up, and sets fire to the terrain it touches for a while. It turns slowly:
## get behind it, where hits on the tank do more.

@export_range(0, 1000, 10, "suffix:px") var keep: float = 330.0
## Hits on the tank do this much more.
@export_range(1, 10, 0.1) var tank_takes: float = 2.0
@export_group("Jet")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.2
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.8
@export_range(0, 10, 0.1, "suffix:s") var spray: float = 2.4
@export_range(0, 3000, 10, "suffix:px/s") var jet_speed: float = 640.0
## How long the fire flies (with its speed, how far).
@export_range(0.05, 3, 0.05, "suffix:s") var flight: float = 0.75
## Half a flame's width at its biggest.
@export_range(1, 200, 1, "suffix:px") var width: float = 34.0
@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.15
@export_group("Fire on the terrain")
@export_range(0, 20, 0.1, "suffix:s") var burns: float = 2.4
@export_range(1, 200, 1, "suffix:px") var patch: float = 24.0
@export_range(0, 60, 1) var most: int = 14
const PUFFS: float = 42.0  ## flames a second


func draw_reach() -> float:
	return jet_speed * flight + 200.0


## A hit from behind is on the tank.
static func on_tank(face: float, n: Vector2) -> bool:
	return n != Vector2.ZERO and n.dot(Vector2.from_angle(face)) > 0.45


func guard(e: Enemy, dmg: float, n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg * tank_takes if not status and on_tank(e.state.get("face", 0.0), n) else dmg


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("face"):
		e.state.face = to.angle()
	_fires(e, combat, delta)
	var left: float = e.state.get("spraying", 0.0)
	if left > 0.0:
		e.state.spraying = left - delta
		e.state.face = rotate_toward(e.state.face, to.angle(), turn * delta)
		_spray(e, delta)
		Motions.circle(e, to, keep, speed, 2.0, 2.0, delta)
		Motions.cap(e, speed, 0.6)
		if e.state.spraying <= 0.0:
			e.fire = every
		return
	if (to.length() > sight or e.confused()) and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up)
		return
	e.fire -= delta
	e.state.face = rotate_toward(e.state.face, to.angle(), turn * 2.0 * delta)
	if e.fire < wind_up and (e.tell > 0.0 or to.length() < jet_speed * flight):
		if e.tell <= 0.0:
			e.fire = wind_up
		e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		Motions.brake(e, 4.0, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.state.spraying = spray
			Sfx.play(&"release", e.position)
		return
	e.fire = maxf(e.fire, wind_up * 0.5)
	Motions.circle(e, to, keep, speed, 1.5, 3.0, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _nozzle(e: Enemy) -> Vector2:
	return Vector2.from_angle(e.state.get("face", 0.0)) * e.def.radius * 1.55


func _spray(e: Enemy, delta: float) -> void:
	e.state.next = float(e.state.get("next", 0.0)) - delta
	while e.state.next <= 0.0:
		e.state.next += 1.0 / PUFFS
		_jet(e).puff(e.position + _nozzle(e), Vector2.from_angle(e.state.face) * jet_speed + e.vel * 0.3, width, flight, 1, 0.09)


## The fire in the air: loose pieces that swell, slow down and drift up.
func _jet(e: Enemy) -> FoeFlames:
	if not e.state.has("jet"):
		var jet: FoeFlames = FoeFlames.new()
		jet.drag = 1.0
		jet.rise = 230.0
		e.state.jet = jet
		e.state.low = FoeFlames.new()  # (what burns on the terrain)
	return e.state.jet


## The fire in the air and on the terrain.
func _fires(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Vector2 = combat.player.position
	var pr: float = combat.player.radius() * 0.6
	var burning: Array = e.state.get("burning", [])
	var jet: FoeFlames = _jet(e)
	jet.landed = _catch.bind(burning)
	jet.step(delta, FoeKit.solids_of(e))
	jet.hurt(combat)
	var low: FoeFlames = e.state.low
	for i: int in range(burning.size() - 1, -1, -1):
		var b: Dictionary = burning[i]
		b.t -= delta
		if b.t <= 0.0:
			burning.remove_at(i)
			continue
		if p.distance_to(b.at) < patch * 0.8 + pr:
			combat.hurt_player((p - (b.at as Vector2)).normalized())
		if randf() < delta * 9.0 * minf(1.0, b.t):
			low.puff((b.at as Vector2) + Vector2(randf_range(-0.7, 0.7) * patch, patch * 0.4), Vector2(randf_range(-20, 20), -40.0), patch * 0.62, 0.6)
	low.step(delta)
	e.state.burning = burning


func _catch(at: Vector2, burning: Array) -> void:
	for b: Dictionary in burning:
		if at.distance_to(b.at) < patch * 1.3:
			b.t = burns
			return
	if burning.size() >= most:
		burning.pop_front()
	burning.append({ "at": at, "t": burns })


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var face: float = e.state.get("face", 0.0)
	if e.state.has("jet"):
		(e.state.low as FoeFlames).draw(e)
		(e.state.jet as FoeFlames).draw(e)
	var spraying: bool = float(e.state.get("spraying", 0.0)) > 0.0
	var hot: Color = Color("#ff5a1f")
	e.draw_set_transform(Vector2.ZERO, face)
	# the tank, pulsing as it empties
	var throb: float = 1.0 + (0.05 * sin(t * 40.0) if spraying else 0.0) + 0.12 * e.tell
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, [Vector2(-r * 1.55 * throb, s * r * 0.12), Vector2(-r * 1.4 * throb, s * r * 0.72 * throb), Vector2(-r * 0.45, s * r * 0.72 * throb), Vector2(-r * 0.35, s * r * 0.12)],
			hot if e.flash <= 0.0 else Color.WHITE, 4.0)
		e.draw_line(Vector2(-r * 1.1, s * r * 0.2), Vector2(-r * 1.1, s * r * 0.66), FoeKit.CREAM, 6.0)
	FoeKit.poly(e, [Vector2(-r * 0.7, -r * 0.62), Vector2(r * 0.15, -r * 0.85), Vector2(r * 0.72, -r * 0.4), Vector2(r * 0.72, r * 0.4), Vector2(r * 0.15, r * 0.85), Vector2(-r * 0.7, r * 0.62)],
		FoeKit.blink(col, e.tell), 4.0)
	FoeKit.poly(e, [Vector2(r * 0.6, -r * 0.24), Vector2(r * 1.3, -r * 0.17), Vector2(r * 1.55, -r * 0.32), Vector2(r * 1.55, r * 0.32), Vector2(r * 1.3, r * 0.17), Vector2(r * 0.6, r * 0.24)],
		Color("#8d98a8"), 4.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(r * 0.22, s * r * 0.4), r * 0.24, Vector2.RIGHT, FoeKit.INK if spraying else Color.TRANSPARENT)
	var lick: float = r * (0.25 + 0.9 * e.tell) * (0.8 + 0.2 * sin(t * 31.0))  # the pilot light
	if not spraying:
		FoeKit.poly(e, [Vector2(r * 1.6, -r * 0.14), Vector2(r * 1.6 + lick, 0), Vector2(r * 1.6, r * 0.14)], Color("#ffb03c"), 3.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
