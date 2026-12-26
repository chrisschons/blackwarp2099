@tool
class_name StriderBrain
extends EnemyBrain
## A walking tank on four long legs, each finding its own footing. It keeps its range, and by turns:
## a main laser (a thin line follows you, locks, then the beam, which sweeps slowly after you) and
## quick bursts from the turret on its back.

const LEG_X: PackedFloat32Array = [-1.75, -0.85, 0.85, 1.75]

## Body height over the ground.
@export_range(40, 500, 5, "suffix:px") var stand: float = 190.0
@export_range(0, 2000, 10, "suffix:px") var keep: float = 520.0
@export_group("Laser")
@export_range(0, 30, 0.1, "suffix:s") var every: float = 5.5
@export_range(0, 5, 0.05, "suffix:s") var charge: float = 1.5
## It stops following you this long before it fires.
@export_range(0, 3, 0.05, "suffix:s") var lock: float = 0.4
@export_range(0, 5, 0.05, "suffix:s") var fire_time: float = 1.3
@export_range(1, 200, 1, "suffix:px") var width: float = 34.0
@export_range(0, 3, 0.05, "suffix:rad/s") var sweep: float = 0.22
@export_range(0, 5000, 50, "suffix:px") var reach: float = 2400.0
@export_group("Turret")
@export var shot: ProjectileDef
@export_range(0, 10, 0.1, "suffix:s") var burst_every: float = 2.2
@export_range(1, 20, 1) var burst: int = 4
@export_range(0, 1, 0.01, "suffix:s") var gap: float = 0.1
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 400.0


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	var r: float = e.def.radius
	var to: Vector2 = combat.player.position - _muzzle(e)
	if not e.state.has("laser"):
		e.state.laser = every * 0.6
		e.state.gun = burst_every
		e.state.a = to.angle()
	var near: bool = to.length() < sight and not e.confused()
	var firing: float = e.state.get("firing", 0.0)
	var vx: float = 0.0
	if firing > 0.0:  # the beam
		e.state.firing = firing - delta
		e.state.a = rotate_toward(e.state.a, to.angle(), sweep * delta)
		var dir: Vector2 = Vector2.from_angle(e.state.a)
		e.state.len = FoeKit.beam_length(solids, _muzzle(e), dir, reach)
		FoeKit.hurt_line(combat, _muzzle(e), _muzzle(e) + dir * e.state.len, width * 0.5, 2.0)
		combat.add_shake(1.2)
	else:
		e.state.laser -= delta if near or e.state.laser < charge else 0.0
		if e.state.laser < charge:  # charging: it plants its feet
			e.tell = 1.0 - maxf(0.0, e.state.laser) / charge
			if e.state.laser > lock:
				e.state.a = rotate_toward(e.state.a, to.angle(), 2.6 * delta)
			e.state.len = FoeKit.beam_length(solids, _muzzle(e), Vector2.from_angle(e.state.a), reach)
			if e.state.laser <= 0.0:
				e.tell = 0.0
				e.state.laser = every
				e.state.firing = fire_time
				Sfx.play(&"release_full", e.position)
		elif near:
			if absf(to.x) > keep + 60.0:
				vx = signf(to.x) * speed
			elif absf(to.x) < keep - 120.0:
				vx = -signf(to.x) * speed * 0.8
			_turret(e, to, delta)
	_walk(e, solids, vx, r, delta)


func _turret(e: Enemy, to: Vector2, delta: float) -> void:
	e.state.gun -= delta
	if e.state.gun > 0.0:
		return
	var left: int = e.state.get("left", 0)
	left = burst - 1 if left == 0 else left - 1
	e.shoot(shot, (to + Vector2(0, e.def.radius)).normalized().rotated(randf_range(-0.06, 0.06)) * shot_speed, Vector2(0, -e.def.radius * 1.15))
	e.state.left = left
	e.state.gun = gap if left > 0 else burst_every


## The body glides at its height; each foot stays put until it's too far behind, then steps over.
func _walk(e: Enemy, solids: Solids, vx: float, r: float, delta: float) -> void:
	var x: float = e.position.x + vx * delta
	if vx != 0.0 and solids.has_point_fast(Vector2(x + signf(vx) * r * 1.6, e.position.y)):
		x = e.position.x
		vx = 0.0
	var ground: float = FoeKit.floor_y(solids, Vector2(x, e.position.y), stand + 260.0)
	if is_nan(ground):  # nothing under it: it drops
		e.vel.y = minf(e.vel.y + 1200.0 * delta, 700.0)
		e.position = Vector2(x, e.position.y + e.vel.y * delta)
	else:
		e.vel.y = 0.0
		var bob: float = sin(e.clock * 3.0) * 4.0
		e.position = Vector2(x, lerpf(e.position.y, ground - stand + bob, 1.0 - exp(-delta * 5.0)))
	FoeKit.keep_in(e, r)
	var feet: Array = e.state.get("feet", [])
	if feet.is_empty():
		for i: int in 4:
			var at: Vector2 = _footing(solids, e.position + Vector2(LEG_X[i] * r, 0))
			feet.append({ "at": at, "from": at, "to": at, "t": 1.0 })
		e.state.feet = feet
	var moving: int = 0
	for f: Dictionary in feet:
		if f.t < 1.0:
			moving += 1
			f.t = minf(1.0, f.t + delta / 0.26)
			f.at = (f.from as Vector2).lerp(f.to, f.t) - Vector2(0, sin(f.t * PI) * 46.0)
			if f.t >= 1.0:
				Combat.current.fx.play(EffectDef.find(&"dust-puff"), { "at": f.to, "dir": Vector2.UP, "power": 0.6 })
	for i: int in 4:
		var f: Dictionary = feet[i]
		var want: Vector2 = e.position + Vector2(LEG_X[i] * r + vx * 0.4, 0)
		var lost: bool = (f.at as Vector2).distance_to(e.position) > stand * 2.2  # (it fell, say)
		if f.t >= 1.0 and (lost or moving < 2 and absf((f.at as Vector2).x - want.x) > r * 0.6):
			f.from = f.at
			f.to = _footing(solids, want)
			f.t = 0.0
			moving += 1


func _footing(solids: Solids, from: Vector2) -> Vector2:
	var y: float = FoeKit.floor_y(solids, from, stand * 1.7)
	return Vector2(from.x, y if not is_nan(y) else from.y + stand)


func _muzzle(e: Enemy) -> Vector2:
	return e.position + Vector2(0, e.def.radius * 0.35)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var dark: Color = col.darkened(0.45)
	var feet: Array = e.state.get("feet", [])
	for i: int in feet.size():  # legs: hip, knee (out and up), foot
		var hip: Vector2 = Vector2(LEG_X[i] * r * 0.45, r * 0.3)
		var foot: Vector2 = (feet[i].at as Vector2) - e.position
		var knee: Vector2 = _knee(hip, foot, stand * 0.72, signf(LEG_X[i]))
		var c: Color = dark if i in [0, 3] else col.darkened(0.2)
		for leg: Array in [[hip, knee, r * 0.3], [knee, foot, r * 0.2]]:
			e.draw_line(leg[0], leg[1], FoeKit.INK, leg[2] + 6.0)
			e.draw_line(leg[0], leg[1], c, leg[2])
		FoeKit.disc(e, knee, r * 0.2, col, 3.0)
		FoeKit.poly(e, [foot + Vector2(-r * 0.3, 0), foot + Vector2(0, -r * 0.3), foot + Vector2(r * 0.3, 0)], c, 3.0)
	FoeKit.poly(e, [Vector2(-r * 1.25, -r * 0.1), Vector2(-r * 0.8, -r * 0.65), Vector2(r * 0.8, -r * 0.65), Vector2(r * 1.25, -r * 0.1),
		Vector2(r * 0.85, r * 0.55), Vector2(-r * 0.85, r * 0.55)], col, 4.0)
	e.draw_line(Vector2(-r * 1.1, -r * 0.05), Vector2(r * 1.1, -r * 0.05), FoeKit.INK, 4.0)
	var aim: Vector2 = Combat.current.player.position - e.position if Combat.current != null else Vector2.RIGHT
	e.draw_set_transform(Vector2(0, -r * 0.95), aim.angle())  # the turret
	e.draw_rect(Rect2(0, -r * 0.13, r * 0.95, r * 0.26), FoeKit.INK)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.disc(e, Vector2(0, -r * 0.85), r * 0.38, dark, 3.0)
	var muzzle: Vector2 = Vector2(0, r * 0.35)
	var dir: Vector2 = Vector2.from_angle(e.state.get("a", 0.0))
	var length: float = e.state.get("len", 0.0)
	if e.tell > 0.0:
		FoeKit.aim_line(e, muzzle, muzzle + dir * length, e.tell, Color("#ff3f5f"))
	FoeKit.disc(e, muzzle, r * 0.42, FoeKit.INK)
	e.draw_circle(muzzle, r * (0.18 + 0.2 * e.tell), Color("#ff3f5f").lerp(Color.WHITE, e.tell))
	if float(e.state.get("firing", 0.0)) > 0.0:
		FoeKit.beam(e, muzzle + dir * r * 0.4, muzzle + dir * length, width * minf(1.0, e.state.firing * 8.0), Color("#ff3f5f"), t)
	return true


## The joint between two bones of length l, bent to `side`.
static func _knee(a: Vector2, b: Vector2, l: float, side: float) -> Vector2:
	var half: float = minf(a.distance_to(b) * 0.5, l)
	return (a + b) * 0.5 + Vector2(side, -0.35).normalized() * sqrt(maxf(0.0, l * l - half * half))


func draw_reach() -> float:
	return reach
