@tool
class_name SquibBrain
extends EnemyBrain
## A bomb with fins (kamikaze). It weaves toward you; close, it stops, blinks and lines up, then darts
## straight at that spot and goes off: on you, on terrain, or at the end of its dart. Shot down, its
## blast hurts the enemies round it and not you.

@export_range(0, 1000, 10, "suffix:px") var near: float = 360.0
@export_range(0, 3, 0.05, "suffix:s") var aim_time: float = 0.5
@export_range(0, 3000, 10, "suffix:px/s") var dart_speed: float = 950.0
@export_range(0, 3, 0.05, "suffix:s") var dart_time: float = 0.6
@export_range(0, 500, 5, "suffix:px") var blast: float = 125.0
## To the enemies round it when it's shot down.
@export_range(0, 200, 1) var foe_damage: float = 10.0


func draw_reach() -> float:
	return dart_speed * dart_time


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var mode: StringName = e.state.get("mode", &"seek")
	FoeKit.turn_to(e, e.aim.x, delta)
	e.state.t = float(e.state.get("t", 0.0)) - delta
	if e.confused() and mode != &"dart":
		e.tell = 0.0
		e.state.mode = &"seek"
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		return
	match mode:
		&"seek":
			e.tell = 0.0
			e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), 5.0 * delta))
			if to.length() < sight:
				Motions.seek(e, to, speed, 3.0, delta)
				e.vel += to.normalized().orthogonal() * cos(e.clock * 4.5) * speed * 4.0 * delta
			else:
				Motions.go_home(e, speed, 2.0, delta)
			Motions.separate(e, combat.enemies, e.def.radius * 5.0, 900.0, delta)
			Motions.cap(e, speed, 1.0)
			if to.length() < near:
				e.state.mode = &"aim"
				e.state.t = aim_time
		&"aim":
			Motions.brake(e, 9.0, delta)
			e.tell = clampf(1.0 - e.state.t / aim_time, 0.001, 1.0)
			if e.tell < 0.75:  # (then it's committed)
				e.aim = to.normalized()
			if e.state.t <= 0.0:
				e.state.mode = &"dart"
				e.state.t = dart_time
				Sfx.play(&"release", e.position)
		&"dart":
			e.tell = 1.0
			e.vel = e.aim * dart_speed
			var solids: Solids = FoeKit.solids_of(e)
			if e.state.t <= 0.0 or to.length() < e.def.radius + combat.player.radius() + 6.0 \
					or solids != null and solids.has_point_fast(e.position + e.aim * e.def.radius * 1.5):
				e.state.gone_off = true
				FoeBlast.burst(e, e.position, blast, e.def.color, true, 0.0)
				e.die()


func died(e: Enemy, _combat: Combat) -> void:
	if not e.state.get("gone_off", false):
		FoeBlast.burst(e, e.position, blast * 0.8, FoeKit.CREAM, false, foe_damage)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	if e.state.get("mode", &"") == &"aim":
		var end: Vector2 = e.aim * dart_speed * dart_time
		FoeKit.aim_line(e, e.aim * r, end, e.tell, e.def.color)
	var flip: float = -1.0 if e.aim.x < 0.0 else 1.0
	var swell: float = 1.0 + 0.25 * e.tell * absf(sin(t * 30.0))
	e.draw_set_transform(Vector2.ZERO, e.aim.angle(), Vector2(1.0, flip))
	var wag: float = sin(e.clock * 16.0) * r * 0.3
	FoeKit.poly(e, [Vector2(-r * 0.7, 0), Vector2(-r * 1.9, -r * 0.8 + wag), Vector2(-r * 1.5, wag), Vector2(-r * 1.9, r * 0.8 + wag)], col.darkened(0.4), 3.0)
	FoeKit.poly(e, [Vector2(r * 0.3, -r * 0.7), Vector2(-r * 0.5, -r * 1.6 * FoeKit.trailing(e, 0.5) * flip), Vector2(-r * 0.6, -r * 0.6)], col.darkened(0.4), 3.0)
	FoeKit.disc(e, Vector2.ZERO, r * swell, FoeKit.blink(col, e.tell), 3.0)
	e.draw_arc(Vector2.ZERO, r * 0.72 * swell, -2.2, 2.2, 16, FoeKit.INK, 2.5)
	FoeKit.eye(e, Vector2(r * 0.4, -r * 0.12), r * 0.38, Vector2.RIGHT, FoeKit.INK)
	FoeKit.poly(e, [Vector2(r * 0.95, r * 0.25), Vector2(r * 0.35, r * 0.5), Vector2(r * 0.7, r * 0.62)], FoeKit.CREAM)
	e.draw_set_transform(Vector2.ZERO)
	return true
