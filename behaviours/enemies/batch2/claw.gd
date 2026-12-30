@tool
class_name ClawBrain
extends BossBrain
## The Odd. The claw out of an arcade machine, on a cable from somewhere above. It lines up over you (a light shows where), drops, and shuts. If it has you it takes you up, shakes you, and throws you: mash
## before that. If it misses it takes a moment to wind back up. Sometimes it drops prizes.

@export var prize: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var above: float = 360.0
@export_range(1, 60, 1) var presses: int = 12
@export_range(0, 4000, 10, "suffix:px/s") var drop: float = 1300.0


func attacks() -> Array[StringName]:
	return [&"line_up", &"line_up", &"prizes"]


func draw_reach() -> float:
	return 2200.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.open = 0.5


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	e.state.next = 0.3
	go(e, attack, 1.25 if attack == &"line_up" else 2.0)
	if attack == &"line_up":
		Sfx.play(&"charge", e.position)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.open = move_toward(e.state.open, 0.45 + 0.08 * sin(e.clock * 3.0), delta * 2.0)
	_over(e, combat.player.position + Vector2(sin(e.clock * 0.9) * 260.0, -above), delta, 1.0)


func _over(e: Enemy, want: Vector2, delta: float, k: float) -> void:
	e.vel = e.vel.lerp(((want - e.position) * 3.5).limit_length(speed * k), 1.0 - exp(-delta * 6.0))
	shift(e, e.vel * delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var p: Player = combat.player
	var t: float = e.state.t
	match mode:
		&"line_up":
			e.tell = clampf(1.0 - t / 1.25, 0.001, 1.0)
			e.state.open = move_toward(e.state.open, 1.0, delta * 2.0)
			_over(e, p.position + Vector2(0, -above), delta, 1.7 if e.tell < 0.75 else 0.0)
			if t <= 0.0:
				e.tell = 0.0
				e.vel = Vector2.ZERO
				e.state.floor = e.position.y + above + 190.0
				go(e, &"drop", 1.6)
				Sfx.play(&"release", e.position)
		&"drop":
			e.vel = Vector2(0, drop)
			shift(e, e.vel * delta)
			var mouth: Vector2 = e.position + Vector2(0, e.def.radius * 1.3)
			var solids: Solids = FoeKit.solids_of(e)
			if mouth.distance_to(p.position) < e.def.radius * 1.05 and HeldLook.grab(e, HeldLook.Kind.CLAW, presses, 5.0, FoeArt.STEEL_LIGHT):
				go(e, &"lift", 2.6)
			elif e.position.y > float(e.state.floor) or t <= 0.0 or (solids != null and solids.has_point_fast(mouth)):
				combat.add_shake(6.0)
				FoeKit.dirt(combat, mouth, Vector2.UP, 10, 1.3)
				if angry(e):
					SonicWave.sing(e, mouth, 0.0, PI, 420.0, 420.0, e.def.color, { "lines": 2, "thick": 7.0 })
				Sfx.play(&"block", e.position)
				go(e, &"stuck", 1.3)
		&"stuck":
			e.state.open = move_toward(e.state.open, 0.0, delta * 8.0)
			if t <= 0.0:
				rest(e)
		&"lift":
			e.state.open = move_toward(e.state.open, 0.12, delta * 8.0)
			if not p.grip.held_by(e):
				e.state.stun = 1.4
				go(e, &"stuck", 1.4)
				return
			_over(e, e.position + Vector2(sin(e.clock * 9.0) * 90.0, -120.0), delta, 1.0)
			p.position = e.position + Vector2(0, e.def.radius * 1.3)
			p.velocity = Vector2.ZERO
			if t <= 0.0:
				p.grip.let_go()
				var d: Vector2 = Vector2(1.0 if randf() < 0.5 else -1.0, 0.75).normalized()
				combat.hurt_player(d, 2.0)
				p.dash(0.4, d * 1300.0)
				combat.add_shake(7.0)
				rest(e)
		&"prizes":
			_over(e, p.position + Vector2(sin(e.clock * 2.4) * 380.0, -above), delta, 1.8)
			e.state.open = 0.5 + 0.5 * sin(e.clock * 20.0)
			e.state.next -= delta
			if e.state.next <= 0.0:
				e.state.next = 0.13
				e.shoot(prize, Vector2(randf_range(-110.0, 110.0), 40.0), Vector2(0, e.def.radius))
			if t <= 0.0:
				rest(e)


func always(e: Enemy, _combat: Combat, delta: float) -> void:
	FoeKit.stunned(e, delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var open: float = e.state.get("open", 0.5)
	var mode: StringName = e.state.get("mode", &"rest")
	if mode == &"line_up":
		e.draw_colored_polygon([Vector2(-r * 0.5, r), Vector2(r * 0.5, r), Vector2(r * 1.5, above + 160.0), Vector2(-r * 1.5, above + 160.0)], Color(e.def.color, 0.1 + 0.2 * e.tell))
	var top: float = -e.position.y - 40.0
	e.draw_line(Vector2(0, -r), Vector2(sin(t * 2.0) * 4.0, top), FoeKit.INK, 15.0)
	var n: int = int(-top / 34.0)
	for i: int in mini(n, 60):
		e.draw_line(Vector2(-4, -r - i * 34.0), Vector2(4, -r - i * 34.0 - 16.0), FoeArt.STEEL_LIGHT, 5.0)
	for i: int in 3:  # the three fingers (the middle one behind)
		var s: float = [0.0, -1.0, 1.0][i]
		var a: Vector2 = Vector2(s * 0.55, 0.35) * r
		var b: Vector2 = Vector2(s * (0.75 + 0.85 * open), 1.1) * r
		var c: Vector2 = Vector2(s * (0.12 + 0.75 * open), 2.0 - 0.1 * open) * r
		FoeKit.limb(e, [a, b, c], r * 0.17, r * 0.06, FoeArt.STEEL_LIGHT if i > 0 else FoeArt.STEEL, 4.0)
		FoeKit.disc(e, b, r * 0.15, col, 4.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.55, -1.05), Vector2(0.55, -1.05), Vector2(1.0, -0.35), Vector2(0.95, 0.35), Vector2(0.5, 0.7), Vector2(-0.5, 0.7), Vector2(-0.95, 0.35), Vector2(-1.0, -0.35)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 5.0)
	for i: int in 7:  # lamps round it
		e.draw_circle(Vector2(-0.78 + i * 0.26, 0.42 - 0.05 * absi(i - 3)) * r, r * 0.07, Color.WHITE if (i + int(t * 8.0)) % 3 == 0 else Color("#ffd447"))
	var look: Vector2 = Combat.current.player.position - e.position
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * 0.38, -0.3) * r, r * 0.29, look)
	FoeKit.dizzy(e, r * 1.3, t)
	return true
