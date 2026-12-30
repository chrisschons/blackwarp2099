@tool
class_name RiderBrain
extends BossBrain
## The Odd. No bigger than you, on a board like yours, out of the other side of the glass. It dodges shots, dashes, throws a fan, cuts across you with a blade, and drops a trail that stays. Below half health the
## glass breaks: there are three of it. Only one bleeds; it's the one whose board leaves a light.

@export var shot: ProjectileDef
@export var ball: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 400.0
@export_range(0, 4000, 10, "suffix:px/s") var dash: float = 1750.0
@export_range(0, 10, 0.05, "suffix:s") var dodge_every: float = 0.9


func attacks() -> Array[StringName]:
	return [&"burst", &"cut", &"trail", &"fan", &"cut"]


func draw_reach() -> float:
	return 1400.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.ghosts = []
	e.state.after = []
	e.state.dodge = 0.0


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.state.next = 0.25
	e.aim = (combat.player.position - e.position).normalized()
	if attack == &"cut":
		e.state.cuts = 3 if not angry(e) else 5
		go(e, &"aim", 0.45)
		return
	go(e, attack, { &"burst": 1.3, &"trail": 1.5, &"fan": 1.4 }[attack])


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	_ride(e, combat, delta, 1.0)


## Keeps its distance, always moving, and jinks out of the way of your shots.
func _ride(e: Enemy, combat: Combat, delta: float, k: float) -> void:
	var off: Vector2 = (e.position - combat.player.position).normalized()
	var way: float = 1.0 if int(e.clock / 2.7) % 2 == 0 else -1.0
	glide(e, combat.player.position + off.rotated(0.75 * way) * keep, delta, k, 5.0)
	e.state.dodge = float(e.state.dodge) - delta
	if e.state.dodge <= 0.0 and Input.is_action_pressed("primary") and absf(angle_difference(off.angle(), combat.player.velocity.angle())) < 3.2:
		e.state.dodge = dodge_every * randf_range(0.7, 1.3)
		e.vel = off.orthogonal() * (1.0 if randf() < 0.5 else -1.0) * dash * 0.75
		combat.fx.sparks(e.position, e.def.color, 6, 0.9)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var to: Vector2 = combat.player.position - e.position
	e.state.next -= delta
	match mode:
		&"burst":
			_ride(e, combat, delta, 0.8)
			e.tell = clampf(1.0 - float(e.state.next) / 0.25, 0.0, 0.99) if int(e.state.n) == 0 else 0.0
			if e.state.next <= 0.0:
				e.state.next = 0.08
				e.state.n = int(e.state.n) + 1
				e.shoot(shot, to.normalized().rotated(0.08 * sin(int(e.state.n) * 1.3)) * 620.0, to.normalized() * 34.0)
		&"fan":
			_ride(e, combat, delta, 0.4)
			if e.state.next <= 0.0 and int(e.state.n) < 3:
				e.state.next = 0.36
				e.state.n = int(e.state.n) + 1
				FoeKit.fan(e, ball, 6 + int(e.state.n), 1.3, 360.0, to.normalized())
		&"trail":  # loops round you, leaving it
			var off: Vector2 = -to.normalized()
			var want: Vector2 = combat.player.position + off.rotated(0.9) * 270.0
			e.vel = e.vel.lerp((want - e.position).normalized() * speed * 1.9, 1.0 - exp(-8.0 * delta))
			shift(e, e.vel * delta)
			if e.state.next <= 0.0:
				e.state.next = 0.075
				FoeHazard.leave(e, FoeHazard.Kind.CLOUD, e.position, 30.0, 2.0, e.def.color, { "arm": 0.35 })
		&"aim":
			e.vel *= exp(-9.0 * delta)
			shift(e, e.vel * delta)
			e.tell = clampf(1.0 - t / 0.45, 0.001, 0.99)
			if e.tell < 0.7:
				e.aim = to.normalized()
			if t <= 0.0:
				e.tell = 0.0
				e.state.cuts = int(e.state.cuts) - 1
				Sfx.play(&"beast_swipe", e.position)
				go(e, &"cutting", 0.3)
			return
		&"cutting":
			var was: Vector2 = e.position
			e.vel = e.aim * dash
			shift(e, e.vel * delta)
			FoeKit.hurt_line(combat, was, e.position + e.aim * 30.0, 30.0)
			if t <= 0.0:
				e.vel *= 0.25
				if int(e.state.cuts) > 0:
					go(e, &"aim", 0.32)
				else:
					rest(e)
			return
	if t <= 0.0:
		rest(e)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	FoeKit.turn_to(e, combat.player.position.x - e.position.x, delta * 2.0)
	var after: Array = e.state.after
	after.append(e.position)
	if after.size() > 22:
		after.pop_front()
	if angry(e) and (e.state.ghosts as Array).is_empty():
		e.state.ghosts = [{ "p": e.position, "a": TAU / 3.0, "next": 0.6 }, { "p": e.position, "a": -TAU / 3.0, "next": 1.1 }]
		combat.fx.ring(e.position, 320.0, Color.WHITE)
		combat.fx.sparks(e.position, Color.WHITE, 26, 2.0)
		combat.add_shake(10.0)
		Sfx.play(&"ice_shatter", e.position)
	for g: Dictionary in e.state.ghosts:  # the other two: round you, a third of a turn on
		var p: Vector2 = combat.player.position
		g.p = toward(g.p, p + (e.position - p).rotated(g.a), 7.0, delta)
		g.next = float(g.next) - delta
		if g.next <= 0.0 and not e.confused():
			g.next = 1.5
			FoeKit.fan(e, shot, 2, 0.16, 460.0, (p - (g.p as Vector2)).normalized(), (g.p as Vector2) - e.position)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var mode: StringName = e.state.get("mode", &"rest")
	var after: Array = e.state.get("after", [])
	for i: int in after.size():
		e.draw_circle((after[i] as Vector2) - e.position + Vector2(0, 14), 2.0 + 0.45 * i, Color(1, 1, 1, 0.03 * i))
	if mode == &"aim":
		FoeKit.aim_line(e, Vector2.ZERO, e.aim * dash * 0.3, e.tell, Color.WHITE)
	for g: Dictionary in e.state.get("ghosts", []):
		_figure(e, (g.p as Vector2) - e.position, FoeArt.side_of(Combat.current.player.position - (g.p as Vector2)), col, t, false, mode)
	_figure(e, Vector2.ZERO, e.state.get("side", 1.0), col, t, true, mode)
	return true


func _figure(e: Enemy, at: Vector2, s: float, col: Color, t: float, real: bool, mode: StringName) -> void:
	var r: float = e.def.radius
	var dark: Color = Color("#1a1428") if e.flash <= 0.0 or not real else Color.WHITE
	var lean: float = clampf(e.vel.x * 0.0004, -0.4, 0.4)
	var put: Callable = func(p: Vector2) -> Vector2: return at + (Vector2(p.x * s, p.y) * r).rotated(lean)
	if real:
		e.draw_colored_polygon([put.call(Vector2(-1.4, 0.95)), put.call(Vector2(-1.4, 1.2)), put.call(Vector2(-2.9 - 0.4 * sin(t * 40.0), 1.08))], Color.WHITE)
	for i: int in 5:  # a scarf
		var u: float = i / 4.0
		e.draw_circle(put.call(Vector2(-0.35 - 1.5 * u, -0.72 + 0.22 * sin(t * 9.0 - i))), r * (0.3 - 0.16 * u), FoeKit.INK)
	for i: int in 5:
		var u: float = i / 4.0
		e.draw_circle(put.call(Vector2(-0.35 - 1.5 * u, -0.72 + 0.22 * sin(t * 9.0 - i))), r * (0.22 - 0.13 * u), col)
	FoeKit.poly(e, [put.call(Vector2(-1.5, 0.95)), put.call(Vector2(1.3, 0.95)), put.call(Vector2(1.8, 0.7)), put.call(Vector2(1.4, 1.25)), put.call(Vector2(-1.4, 1.25))], col, 4.0)
	FoeKit.limb(e, [put.call(Vector2(-0.1, 0.3)), put.call(Vector2(-0.55, 0.6)), put.call(Vector2(-0.6, 0.98))], r * 0.18, r * 0.16, dark)
	FoeKit.limb(e, [put.call(Vector2(0.1, 0.3)), put.call(Vector2(0.65, 0.5)), put.call(Vector2(0.55, 0.98))], r * 0.18, r * 0.16, dark)
	FoeKit.poly(e, [put.call(Vector2(-0.4, -0.55)), put.call(Vector2(0.4, -0.55)), put.call(Vector2(0.3, 0.4)), put.call(Vector2(-0.32, 0.4))], dark, 4.0)
	FoeKit.disc(e, put.call(Vector2(0.08, -0.98)), r * 0.44, dark, 4.0)
	e.draw_line(put.call(Vector2(0.06, -1.02)), put.call(Vector2(0.48, -1.0)), FoeKit.blink(col, e.tell), 7.0)
	if mode == &"aim" or mode == &"cutting":
		var a: float = e.aim.angle() if mode == &"cutting" else -PI / 2.0 - s * 0.8
		var hand: Vector2 = put.call(Vector2(0.35, -0.2))
		FoeKit.poly(e, FoeArt.put([Vector2(0, -0.1), Vector2(2.1, -0.14), Vector2(2.6, 0.04), Vector2(0, 0.12)], hand, a, r), Color.WHITE, 3.0)
	else:
		var to: Vector2 = (Combat.current.player.position - e.position - at).normalized()
		var hand: Vector2 = put.call(Vector2(0.15, -0.15))
		e.draw_line(hand, hand + to * r * 1.4, FoeKit.INK, 14.0)
		e.draw_line(hand, hand + to * r * 1.3, col, 7.0)
