@tool
class_name TorcherBrain
extends EnemyBrain
## A flamethrower with a tank on its back. It circles you spraying a long jet that trails behind its
## aim like water from a hose, and sets fire to the terrain it touches for a while. It turns slowly:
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
## Half its width at the far end.
@export_range(1, 200, 1, "suffix:px") var width: float = 34.0
@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.15
@export_group("Fire on the terrain")
@export_range(0, 20, 0.1, "suffix:s") var burns: float = 2.4
@export_range(1, 200, 1, "suffix:px") var patch: float = 24.0
@export_range(0, 60, 1) var most: int = 14
const PUFFS: float = 30.0  ## a second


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
	if e.state.next > 0.0:
		return
	e.state.next += 1.0 / PUFFS
	var jet: Array = e.state.get("jet", [])
	jet.append({ "at": e.position + _nozzle(e), "vel": Vector2.from_angle(e.state.face) * jet_speed + e.vel * 0.3, "t": 0.0 })
	e.state.jet = jet


## Half as wide as the fire is `k` of the way through its flight.
func _wide(k: float) -> float:
	return lerpf(6.0, width, sqrt(k))


## The fire in the air and on the terrain.
func _fires(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var p: Vector2 = combat.player.position
	var pr: float = combat.player.radius() * 0.6
	var burning: Array = e.state.get("burning", [])
	var jet: Array = e.state.get("jet", [])
	for i: int in range(jet.size() - 1, -1, -1):
		var f: Dictionary = jet[i]
		var was: Vector2 = f.at
		f.t += delta
		f.at = was + (f.vel as Vector2) * delta
		if solids != null and solids.has_point_fast(f.at):
			jet.remove_at(i)
			_catch(burning, was)
		elif f.t >= flight:
			jet.remove_at(i)
		elif p.distance_to(f.at) < _wide(f.t / flight) * 0.8 + pr:
			combat.hurt_player((f.vel as Vector2).normalized())
	for i: int in range(burning.size() - 1, -1, -1):
		var b: Dictionary = burning[i]
		b.t -= delta
		if b.t <= 0.0:
			burning.remove_at(i)
		elif p.distance_to(b.at) < patch * 0.8 + pr:
			combat.hurt_player((p - (b.at as Vector2)).normalized())
	e.state.burning = burning


func _catch(burning: Array, at: Vector2) -> void:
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
	for b: Dictionary in e.state.get("burning", []):
		_draw_patch(e, b, t)
	_draw_jet(e, t)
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


func _draw_jet(e: Enemy, t: float) -> void:
	var jet: Array = e.state.get("jet", [])
	if jet.size() < 2:
		return
	var pts: PackedVector2Array = []
	var half: PackedFloat32Array = []
	for i: int in jet.size():  # (the oldest, furthest out, first)
		var f: Dictionary = jet[i]
		var k: float = f.t / flight
		pts.append((f.at as Vector2) - e.position)
		half.append(_wide(k) * (1.0 + 0.16 * sin(f.t * 60.0 + t * 25.0)) * smoothstep(1.0, 0.82, k))
	if float(e.state.get("spraying", 0.0)) > 0.0:
		pts.append(_nozzle(e))
		half.append(6.0)
	for layer: Array in [[1.0, 5.0, FoeKit.INK], [1.0, 0.0, Color("#ff5a1f")], [0.66, 0.0, Color("#ffb03c")], [0.3, 0.0, Color("#fff3c4")]]:
		var w: PackedFloat32Array = []
		for h: float in half:
			w.append(h * layer[0] + layer[1])
		FoeKit.ribbon(e, pts, w, layer[2])


func _draw_patch(e: Enemy, b: Dictionary, t: float) -> void:
	var at: Vector2 = (b.at as Vector2) - e.position
	var k: float = minf(1.0, float(b.t) / 0.5)
	for layer: Array in [[1.0, Color("#ff5a1f")], [0.55, Color("#ffd447")]]:
		for i: int in 3:
			var x: float = (i - 1) * patch * 0.62
			var h: float = patch * k * layer[0] * (1.3 + 0.5 * sin(t * 17.0 + i * 2.1 + at.x)) * (1.25 if i == 1 else 0.9)
			var tongue: PackedVector2Array = [at + Vector2(x - patch * 0.45 * layer[0], patch * 0.7), at + Vector2(x, patch * 0.7 - h - 1.0), at + Vector2(x + patch * 0.45 * layer[0], patch * 0.7)]
			if layer[0] == 1.0:
				FoeKit.poly(e, tongue, layer[1], 4.0)
			else:
				e.draw_colored_polygon(tongue, layer[1])
