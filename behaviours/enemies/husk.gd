@tool
class_name HuskBrain
extends EnemyBrain
## In a shield all round that nothing but a Beast attack breaks. A rammer (`shot` empty) closes in, winds up
## and charges; a gunner keeps its distance and fires fans of shots. Breaking the shield stuns it.

@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.4
@export_range(0, 1000, 10, "suffix:px") var keep: float = 210.0
@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.2
@export_range(0, 3, 0.05, "suffix:s") var wind_up: float = 0.55
@export_group("Rammer")
@export_range(0, 3000, 10, "suffix:px/s") var charge_speed: float = 700.0
@export_range(0, 3, 0.05, "suffix:s") var charge_time: float = 0.5
@export_group("Gunner")
@export var shot: ProjectileDef
@export_range(1, 20, 1) var shots: int = 5
@export_range(0, 3, 0.05, "suffix:rad") var arc: float = 0.8
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 300.0


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun)


func think(e: Enemy, combat: Combat, delta: float) -> void:
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.fire = 0.8
		return
	var to: Vector2 = combat.player.position - e.position
	if float(e.state.get("charge", 0.0)) > 0.0:
		e.state.charge -= delta
		e.vel = e.aim * charge_speed
		return
	if to.length() > sight or e.confused():
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.tell = 0.0
		e.fire = maxf(e.fire, wind_up + 0.3)
		return
	e.fire -= delta
	if e.fire < wind_up:  # winding up: it stops
		Motions.brake(e, 8.0, delta)
		e.tell = 1.0 - maxf(0.0, e.fire) / wind_up
		if e.fire > wind_up * 0.3:
			e.aim = to.normalized()  # (then it's committed)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.fire = every
			if shot == null:
				e.state.charge = charge_time
			else:
				FoeKit.fan(e, shot, shots, arc, shot_speed, e.aim, e.aim * e.def.radius * 1.4)
		return
	e.aim = to.normalized()
	Motions.keep_distance(e, to, keep, speed, 4.0, 0.8, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 3.2, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func touched(e: Enemy) -> void:
	e.state.charge = 0.0


func draw_reach() -> float:
	return 500.0


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var body: Color = FoeKit.blink(col, e.tell)
	e.draw_set_transform(Vector2.ZERO, e.aim.angle())
	if shot == null:  # a ram's head
		FoeKit.poly(e, [Vector2(r * 1.05, -r * 0.35), Vector2(r * 1.05, r * 0.35), Vector2(-r * 0.2, r * 0.9), Vector2(-r * 0.9, r * 0.4),
			Vector2(-r * 0.9, -r * 0.4), Vector2(-r * 0.2, -r * 0.9)], body, 3.0)
		for s: float in [-1.0, 1.0]:
			e.draw_arc(Vector2(0, s * r * 0.6), r * 0.45, s * 0.4, s * 4.2, 12, FoeKit.INK, r * 0.24)
	else:  # three barrels
		for i: int in 3:
			e.draw_line(Vector2.ZERO, Vector2.from_angle((i - 1) * 0.5) * r * 1.15, FoeKit.INK, r * 0.4)
		FoeKit.disc(e, Vector2.ZERO, r * 0.8, body, 3.0)
	FoeKit.eye(e, Vector2(r * 0.25, 0), r * 0.32, Vector2.RIGHT)
	if e.tell > 0.0 and shot == null:
		FoeKit.aim_line(e, Vector2(r * 1.6, 0), Vector2(charge_speed * charge_time, 0), e.tell, e.def.color)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.draw_bubble(e, r * 1.55, t)
	return true
