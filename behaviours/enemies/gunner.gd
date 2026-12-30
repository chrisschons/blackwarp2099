@tool
class_name GunnerBrain
extends SoldierBrain
## A soldier on a hoverboard with a rotary gun as big as it is, fed from the ammo tank on its back. The barrels
## spin up, then it pours out bullets, all dead level, some higher and some lower. It drifts up and down after
## you as it fires: get over or under the stream. A shield on the gun takes whatever hits it from the front: shoot
## it from above, below or behind (the shield comes round after it as it turns), or smash it with a Beast attack.

@export var shot: ProjectileDef
@export_group("Stream")
@export_range(0, 20, 0.1, "suffix:s") var fires: float = 3.4
@export_range(1, 60, 1, "suffix:/s") var rate: float = 24.0
@export_range(0, 3000, 10, "suffix:px/s") var shot_speed: float = 640.0
## As far above and below the gun's middle as they come out.
@export_range(0, 200, 1, "suffix:px") var scatter: float = 30.0
## How fast it follows you up and down as it fires, as a share of its speed.
@export_range(0, 1, 0.05) var drifts: float = 0.3

@export_group("Shield")
## Covers this much either side of straight ahead.
@export_range(0, 3.2, 0.05, "suffix:rad") var arc: float = 0.9
@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.6

const LONG: float = 2.35  ## from its hip to its muzzle, in radii


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun, pointing(e, 0.0), arc)


func _hip(e: Enemy) -> Vector2:
	return FoeKit.carried(e, Vector2(0.15, 0.18) * e.def.radius)


## The gun's middle is level with you, not its own.
func think(e: Enemy, combat: Combat, delta: float) -> void:
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 5.0, delta)
		FoeKit.turn_to(e, e.state.get("side", 1.0), delta)
		e.tell = 0.0
		e.state.left = 0.0
		e.fire = wind_up + 0.4
		return
	var left: float = e.state.get("left", 0.0)
	var busy: bool = left > 0.0 or e.tell > 0.0
	ride(e, combat, false, _hip(e).y, drifts if busy else 1.0, delta)
	var spin: float = move_toward(float(e.state.get("spin", 0.0)), 1.0 if busy else 0.0, delta / maxf(wind_up, 0.05) * (1.0 if busy else 0.6))
	e.state.spin = spin
	e.state.turned = float(e.state.get("turned", 0.0)) + spin * 26.0 * delta
	if left > 0.0:
		e.state.left = left - delta
		if e.state.left <= 0.0:
			e.fire = every
		if ready(e):
			_pour(e, delta)
		return
	if e.tell <= 0.0 and ((combat.player.position - e.position).length() > sight or e.confused()):
		return
	e.fire -= delta
	if e.fire > wind_up:
		return
	e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
	if e.fire <= 0.0:
		e.tell = 0.0
		e.state.left = fires
		e.state.next = 0.0


func _pour(e: Enemy, delta: float) -> void:
	var s: float = e.state.side
	e.state.next = float(e.state.get("next", 0.0)) - delta
	while e.state.next <= 0.0:
		e.state.next += 1.0 / rate
		e.shoot(shot, Vector2(s * shot_speed, 0), _hip(e) + Vector2(s * e.def.radius * LONG, randf_range(-scatter, scatter)))
		e.vel.x -= s * 14.0
		e.state.hop = 1.0
	e.state.hop = maxf(0.0, float(e.state.get("hop", 0.0)) - delta * 14.0)


## The ammo tank.
func _draw_pack(e: Enemy, col: Color, t: float) -> void:
	var r: float = e.def.radius
	var at: Vector2 = FoeKit.carried(e, Vector2(-0.98, -0.3) * r, 0.6)
	var hop: float = float(e.state.get("hop", 0.0)) * 2.5
	at.y += sin(t * 70.0) * hop
	FoeKit.poly(e, [at + Vector2(-0.5, -0.85) * r, at + Vector2(0.5, -0.85) * r, at + Vector2(0.5, 0.85) * r, at + Vector2(-0.5, 0.85) * r], col.darkened(0.25), 4.0)
	for y: float in [-0.85, 0.85]:
		FoeKit.poly(e, [at + Vector2(-0.58, y - 0.14) * r, at + Vector2(0.58, y - 0.14) * r, at + Vector2(0.58, y + 0.14) * r, at + Vector2(-0.58, y + 0.14) * r], Color("#5b6478"), 4.0)
	for i: int in 3:
		e.draw_line(at + Vector2(-0.34, -0.45 + i * 0.42) * r, at + Vector2(0.34, -0.45 + i * 0.42) * r, Color("#ffd977"), 7.0)


func _draw_weapon(e: Enemy, col: Color, t: float) -> void:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var firing: bool = float(e.state.get("left", 0.0)) > 0.0 and ready(e)
	var at: Vector2 = _hip(e) + (Vector2(sin(t * 90.0) * 2.0 - s * 3.0, sin(t * 77.0) * 1.5) if firing else Vector2.ZERO)
	var dir: Vector2 = pointing(e, 0.0)
	var over: float = -1.0 if FoeKit.trailing(e) < 0.0 else 1.0
	var tank: Vector2 = FoeKit.carried(e, Vector2(-0.98, 0.35) * r, 0.6)
	var belt: PackedVector2Array = []  # from the tank to the gun, sagging
	for i: int in 9:
		var u: float = i / 8.0
		belt.append(tank.lerp(at + dir * r * 0.1, u) + Vector2(0, sin(u * PI) * r * 0.55))
	e.draw_polyline(belt, FoeKit.INK, 15.0)
	for i: int in 8:
		var u: float = fmod(i / 8.0 + float(e.state.get("turned", 0.0)) * 0.02, 1.0) * 7.99
		var p: Vector2 = belt[int(u)].lerp(belt[int(u) + 1], fmod(u, 1.0))
		e.draw_circle(p, 4.5, Color("#ffd977"))
	e.draw_set_transform(at, dir.angle(), Vector2(1.0, over))
	var steel: Color = Color("#5b6478") if e.flash <= 0.0 else Color.WHITE
	var turned: float = e.state.get("turned", 0.0)
	for i: int in 6:  # the barrels, going round
		var a: float = turned + TAU * i / 6.0
		if cos(a) < -0.2:
			continue
		var y: float = sin(a) * 0.3 * r
		e.draw_line(Vector2(0.6 * r, y), Vector2(LONG * r, y), FoeKit.INK, 13.0)
		e.draw_line(Vector2(0.6 * r, y), Vector2(LONG * r - 3.0, y), steel.lightened(0.05 + 0.25 * maxf(0.0, cos(a))), 7.0)
	for x: float in [1.3, 2.1]:
		FoeKit.poly(e, [Vector2(x - 0.09, -0.46) * r, Vector2(x + 0.09, -0.46) * r, Vector2(x + 0.09, 0.46) * r, Vector2(x - 0.09, 0.46) * r], steel.darkened(0.3), 3.0)
	FoeKit.poly(e, [Vector2(-0.75, -0.4) * r, Vector2(0.5, -0.52) * r, Vector2(0.78, -0.4) * r, Vector2(0.78, 0.42) * r, Vector2(0.5, 0.54) * r, Vector2(-0.75, 0.4) * r], steel, 4.0)
	e.draw_line(Vector2(0.1, -0.7) * r, Vector2(0.1, -0.46) * r, FoeKit.INK, 9.0)
	e.draw_line(Vector2(-0.35, -0.72) * r, Vector2(0.4, -0.72) * r, FoeKit.INK, 11.0)
	e.draw_line(Vector2(-0.3, -0.72) * r, Vector2(0.35, -0.72) * r, col, 5.0)
	if firing and sin(t * 95.0) > -0.3:  # the flash
		var far: float = r * (0.75 + 0.3 * sin(t * 131.0))
		var star: PackedVector2Array = [Vector2(LONG * r, -0.42 * r), Vector2(LONG * r + far * 0.5, -0.2 * r), Vector2(LONG * r + far * 1.5, 0), Vector2(LONG * r + far * 0.5, 0.2 * r), Vector2(LONG * r, 0.42 * r)]
		FoeKit.poly(e, star, Color("#ffd977"), 4.0)
		e.draw_colored_polygon([Vector2(LONG * r, -0.2 * r), Vector2(LONG * r + far, 0), Vector2(LONG * r, 0.2 * r)], Color.WHITE)
	_draw_shield(e)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.dizzy(e, r * 1.5, t)
	for grip: Vector2 in [Vector2(0.08, -0.72 * over), Vector2(-0.55, 0.1 * over)]:  # both hands on it
		var hand: Vector2 = at + grip.rotated(dir.angle()) * r
		FoeKit.limb(e, [Vector2(0.15 * s, -0.4) * r, (hand + Vector2(-0.35 * s, -0.1) * r) * 0.6, hand], r * 0.19, r * 0.16, col.darkened(0.2))
		FoeKit.disc(e, hand, r * 0.19, col, 3.0)


## On the gun, in the gun's own place: a tall plate it fires through.
func _draw_shield(e: Enemy) -> void:
	var r: float = e.def.radius
	var steel: Color = Color("#8d98a8").lerp(Color.WHITE, clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0))
	if e.state.get("broken", false):
		FoeKit.poly(e, [Vector2(1.45, -0.62) * r, Vector2(1.72, -0.5) * r, Vector2(1.6, -0.2) * r, Vector2(1.45, -0.3) * r], steel.darkened(0.2), 4.0)
		return
	var plate: PackedVector2Array = []
	for i: int in 9:
		var y: float = lerpf(-1.75, 1.95, i / 8.0)
		plate.append(Vector2(1.86 - 0.17 * y * y, y) * r)
	for i: int in 9:
		var y: float = lerpf(1.95, -1.75, i / 8.0)
		plate.append(Vector2(1.46 - 0.17 * y * y, y) * r)
	FoeKit.poly(e, plate, steel, 5.0)
	for y: float in [-1.05, 1.15]:
		e.draw_line(Vector2(1.44 - 0.17 * y * y, y) * r, Vector2(1.84 - 0.17 * y * y, y) * r, FoeKit.INK, 4.0)
	FoeKit.poly(e, [Vector2(1.5, -0.42) * r, Vector2(1.95, -0.42) * r, Vector2(1.95, 0.42) * r, Vector2(1.5, 0.42) * r], e.def.color.darkened(0.3), 4.0)
