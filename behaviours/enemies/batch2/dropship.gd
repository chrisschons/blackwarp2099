@tool
class_name DropshipBrain
extends BossBrain
## The Fleet. A fat troop carrier, side-on. It flies in, hangs, drops its ramp and lets soldiers out: more each time. The ramp is where it hurts; its hull shrugs most of it off. Its nose gun keeps you busy
## between.

@export var shot: ProjectileDef
@export var squad: Array[EnemyDef] = []
@export_range(1, 20, 1) var lets_out: int = 3
@export_range(1, 60, 1) var most: int = 8
@export_range(0, 1, 0.05) var hull_takes: float = 0.35
@export_range(0, 2000, 10, "suffix:px") var keep: float = 520.0


func attacks() -> Array[StringName]:
	return [&"open", &"strafe"]


func draw_reach() -> float:
	return 260.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or e.state.get("mode", &"") == &"open" else dmg * hull_takes


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.state.next = 0.8
	go(e, attack, 3.2 if attack == &"open" else 2.4)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	glide(e, combat.player.position + Vector2(-FoeArt.side_of(to) * keep, -150.0), delta, 1.0, 1.5)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	FoeKit.turn_to(e, combat.player.position.x - e.position.x, delta)
	e.state.ramp = move_toward(float(e.state.get("ramp", 0.0)), 1.0 if e.state.mode == &"open" and e.state.t > 0.4 else 0.0, delta * 2.2)
	var s: float = e.state.side
	e.parts = [e.position + Vector2(-1.5 * s, 0) * e.def.radius, e.position + Vector2(1.4 * s, 0.1) * e.def.radius]
	e.part_radius = [e.def.radius * 0.8, e.def.radius * 0.7]


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	e.state.next -= delta
	var s: float = e.state.get("side", 1.0)
	if mode == &"open":
		glide(e, e.position + Vector2(0, sin(e.clock * 3.0) * 8.0), delta)
		e.tell = clampf(1.0 - float(e.state.next) / 0.8, 0.0, 0.99) if e.state.n == 0 else 0.0
		var out: Array = (e.state.get("out", []) as Array).filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Enemy).alive())
		if e.state.next <= 0.0 and e.state.n < lets_out + (1 if angry(e) else 0) and out.size() < most and not squad.is_empty():
			e.state.next = 0.4
			e.state.n = int(e.state.n) + 1
			var o: Enemy = spawn(e, squad[(int(e.state.turn) + int(e.state.n)) % squad.size()], e.position + Vector2(0, 0.95) * e.def.radius, Vector2(randf_range(-120.0, 120.0), 260.0))
			out.append(o)
			Sfx.play(&"block", e.position)
		e.state.out = out
	else:
		idle(e, combat, delta * 0.7)
		if e.state.next <= 0.0:
			e.state.next = 0.13 if fmod(e.state.t, 0.9) > 0.35 else 0.05
			if fmod(e.state.t, 0.9) > 0.35:
				var nose: Vector2 = Vector2(2.1 * s, 0.35) * e.def.radius
				var d: Vector2 = (combat.player.position - e.position - nose).normalized().rotated(randf_range(-0.07, 0.07))
				e.shoot(shot, d * 560.0, nose + d * 20.0)
	if e.state.t <= 0.0:
		rest(e)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var ramp: float = e.state.get("ramp", 0.0)
	var look: Vector2 = Combat.current.player.position - e.position
	e.draw_set_transform(Vector2.ZERO, clampf(e.vel.x * 0.0005, -0.15, 0.15), Vector2(s, 1.0))
	for x: float in [-1.7, 1.25]:  # rotors in rings
		var w: float = r * 0.75
		e.draw_line(Vector2(x * r, -0.4 * r), Vector2(x * r, -1.15 * r), FoeKit.INK, 14.0)
		FoeArt.box(e, Vector2(x, -1.2) * r, Vector2(w + 8.0, r * 0.13), FoeArt.STEEL, 0.0, 4.0)
		e.draw_line(Vector2(x * r - w * cos(t * 30.0), -1.38 * r), Vector2(x * r + w * cos(t * 30.0), -1.38 * r), FoeArt.STEEL_LIGHT, 6.0)
	if ramp > 0.02:  # inside
		FoeKit.poly(e, FoeArt.put([Vector2(-0.7, 0.4), Vector2(0.7, 0.4), Vector2(0.62, 0.95), Vector2(-0.62, 0.95)], Vector2.ZERO, 0.0, r), Color("#ffb03c").lerp(Color.WHITE, 0.4 if e.flash > 0.0 else 0.0), 4.0)
		for k: float in [-1.0, 1.0]:
			e.draw_line(Vector2(k * 0.7, 0.72) * r, Vector2(k * (0.7 + 0.5 * ramp), 0.72 + 0.75 * ramp) * r, FoeKit.INK, 16.0)
			e.draw_line(Vector2(k * 0.7, 0.72) * r, Vector2(k * (0.7 + 0.5 * ramp), 0.72 + 0.72 * ramp) * r, FoeArt.STEEL_LIGHT, 8.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-2.6, -0.95), Vector2(-2.1, -0.95), Vector2(-1.7, -0.35), Vector2(-2.3, 0.1)], Vector2.ZERO, 0.0, r), col.darkened(0.3), 5.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-2.3, -0.3), Vector2(-1.6, -0.72), Vector2(1.1, -0.75), Vector2(1.9, -0.35), Vector2(2.2, 0.15), Vector2(1.7, 0.62), Vector2(-1.6, 0.68)], Vector2.ZERO, 0.0, r), col, 6.0)
	if ramp <= 0.02:
		e.draw_line(Vector2(-0.7, 0.68) * r, Vector2(0.7, 0.68) * r, FoeKit.blink(Color("#ffd447"), e.tell), 10.0)
	FoeKit.poly(e, FoeArt.put([Vector2(1.15, -0.62), Vector2(1.72, -0.32), Vector2(1.95, 0.02), Vector2(1.2, 0.0)], Vector2.ZERO, 0.0, r), Color("#7fe3ff"), 4.0)
	for i: int in 4:
		FoeKit.disc(e, Vector2(-1.2 + i * 0.55, -0.22) * r, r * 0.14, Color("#ffe9a8"), 4.0)
	e.draw_line(Vector2(-1.7, 0.25) * r, Vector2(1.0, 0.25) * r, Color("#c23a4e"), 9.0)
	e.draw_set_transform(Vector2.ZERO)
	var nose: Vector2 = Vector2(1.95 * s, 0.45) * r
	e.draw_line(nose, nose + look.normalized() * r * 0.6, FoeKit.INK, 17.0)
	e.draw_line(nose, nose + look.normalized() * r * 0.57, FoeArt.STEEL_LIGHT, 9.0)
	FoeKit.disc(e, nose, r * 0.2, FoeArt.STEEL, 4.0)
	return true
