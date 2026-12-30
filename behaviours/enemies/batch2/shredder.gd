@tool
class_name ShredderBrain
extends BossBrain
## The Loud. The lead guitarist, on a flying wedge monitor. The solo: a stream of notes that weaves as he plays up and down the neck. The power chord: three waves, one after another,
## each wider. The knee slide: right across the screen, low, with sparks. He turns round at once; he never shows you his back.

@export var shot: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 460.0
@export_range(0, 3000, 10, "suffix:px/s") var note_speed: float = 400.0
@export_range(0, 3000, 10, "suffix:px/s") var slide: float = 1250.0


func attacks() -> Array[StringName]:
	return [&"solo", &"chord", &"slide"]


func draw_reach() -> float:
	return 300.0


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	e.state.next = 0.0
	e.state.n = 0
	go(e, StringName("wind_" + attack), 0.75)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	glide(e, combat.player.position + Vector2(-FoeArt.side_of(to) * keep, sin(e.clock * 1.3) * 120.0), delta)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	if e.state.mode != &"slide":
		FoeKit.turn_to(e, combat.player.position.x - e.position.x, delta)
		e.aim = (combat.player.position - e.position).normalized()
	e.state.strum = move_toward(float(e.state.get("strum", 0.0)), 0.0, delta * 5.0)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var hot: float = 1.4 if angry(e) else 1.0
	match mode:
		&"wind_solo", &"wind_chord", &"wind_slide":
			e.tell = clampf(1.0 - t / 0.75, 0.001, 1.0)
			e.vel *= exp(-5.0 * delta)
			if t <= 0.0:
				e.tell = 0.0
				e.state.way = FoeArt.side_of(e.aim)
				go(e, StringName(String(mode).trim_prefix("wind_")), { &"wind_solo": 2.2, &"wind_chord": 1.1, &"wind_slide": 0.95 }[mode])
		&"solo":
			idle(e, combat, delta * 0.4)
			e.state.next -= delta
			while e.state.next <= 0.0:
				e.state.next += 0.085 / hot
				var n: int = e.state.n
				e.state.n = n + 1
				e.state.strum = 1.0
				var up: float = sin(n * 0.42) * 0.55 + sin(n * 1.7) * 0.12
				e.shoot(shot, e.aim.rotated(up) * note_speed, e.aim * e.def.radius * 2.0)
			if t <= 0.0:
				rest(e)
		&"chord":
			e.state.next -= delta
			if e.state.next <= 0.0 and e.state.n < 3:
				e.state.next = 0.34
				SonicWave.sing(e, e.position + e.aim * e.def.radius, e.aim.angle(), 0.2 + 0.22 * int(e.state.n), 520.0 - 70.0 * int(e.state.n), 1000.0, [Color("#ffd447"), Color("#ff8a3c"), Color("#ff3f6e")][e.state.n], { "lines": 4, "thick": 9.0, "wobble": 13.0, "pitch": 22.0 })
				e.state.n = int(e.state.n) + 1
				e.state.strum = 1.0
				combat.add_shake(4.0)
				Sfx.play(&"beast_shockwave", e.position)
			if t <= 0.0:
				rest(e)
		&"slide":
			var u: float = 1.0 - t / 0.95
			e.vel = Vector2(float(e.state.way) * slide * (1.0 - u * u), (combat.player.position.y - e.position.y) * 2.0)
			shift(e, e.vel * delta)
			if fmod(e.clock, 0.06) < delta:
				combat.fx.sparks(e.position + Vector2(-float(e.state.way) * 20.0, e.def.radius * 1.4), Color("#ffd447"), 4, 1.0)
				if angry(e):
					e.shoot(shot, Vector2(0, -260.0).rotated(randf_range(-0.5, 0.5)))
			if t <= 0.0:
				rest(e)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var mode: StringName = e.state.get("mode", &"rest")
	var sliding: bool = mode == &"slide" or mode == &"wind_slide"
	var strum: float = e.state.get("strum", 0.0)
	if mode == &"wind_slide":
		e.draw_line(Vector2.ZERO, Vector2(s * 800.0 * e.tell, 0), Color(e.def.color, 0.25), r * 2.0)
	var wedge: Vector2 = Vector2(0, r * 1.75)
	FoeKit.poly(e, FoeArt.put([Vector2(-1.3, 0.1), Vector2(1.0, -0.12), Vector2(1.35, 0.5), Vector2(-1.3, 0.5)], wedge, 0.05 * sin(t * 3.0), r) if s > 0.0 else FoeArt.put([Vector2(1.3, 0.1), Vector2(-1.0, -0.12), Vector2(-1.35, 0.5), Vector2(1.3, 0.5)], wedge, 0.05 * sin(t * 3.0), r), FoeArt.AMP, 5.0)
	FoeArt.cone(e, wedge + Vector2(-0.4 * s, 0.28) * r, r * 0.2, col, strum)
	FoeArt.cone(e, wedge + Vector2(0.3 * s, 0.24) * r, r * 0.2, col, strum)
	for x: float in [-0.8, 0.8]:
		e.draw_colored_polygon([wedge + Vector2(x - 0.2, 0.5) * r, wedge + Vector2(x + 0.2, 0.5) * r, wedge + Vector2(x, 1.15 + 0.15 * sin(t * 39.0 + x)) * r], Color("#ff5fae"))
	var body: Vector2 = Vector2(0, r * (0.55 if sliding else 0.0) - 4.0 * absf(sin(t * 6.0)))
	var black: Color = Color("#2b2338") if e.flash <= 0.0 else Color.WHITE
	for leg: float in [-1.0, 1.0]:
		var foot: Vector2 = wedge + Vector2(leg * (0.75 if not sliding else 0.35) - (0.5 * s if sliding else 0.0), 0.02) * r
		FoeKit.limb(e, [body + Vector2(leg * 0.22, 0.45) * r, body.lerp(foot, 0.6) + Vector2(leg * 0.35 + (0.5 * s if sliding else 0.0), 0.2) * r, foot], r * 0.2, r * 0.15, black)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.6, -0.6), Vector2(0.6, -0.6), Vector2(0.42, 0.1), Vector2(0.36, 0.6), Vector2(-0.36, 0.6), Vector2(-0.42, 0.1)], body, (-0.35 if sliding else 0.06 * sin(t * 6.0)) * s, r), black, 4.0)
	e.draw_line(body + Vector2(-0.05, -0.55) * r, body + Vector2(0.05, 0.1) * r, FoeKit.CREAM, 7.0)
	var head: Vector2 = body + Vector2((0.05 - (0.35 if sliding else 0.0)) * s, -1.0) * r
	for i: int in 9:  # hair, thrown about
		var a: float = -PI / 2.0 - s * (1.5 - i * 0.28) + 0.35 * sin(t * 12.0 + i * 0.4) * (0.4 + strum)
		FoeArt.leaf(e, head, a - s * 0.4, r * (1.15 + 0.25 * (i % 3)), r * 0.42, col.darkened(0.12 * (i % 2)))
	FoeKit.disc(e, head, r * 0.42, FoeKit.CREAM if e.flash <= 0.0 else Color.WHITE, 4.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.1 * s, -0.2), Vector2(0.44 * s, -0.16), Vector2(0.34 * s, 0.04), Vector2(-0.05 * s, 0.02)], head, 0.0, r), FoeKit.INK, 2.0)
	FoeKit.poly(e, FoeArt.put([Vector2(0.05 * s, 0.14), Vector2(0.36 * s, 0.12), Vector2(0.2 * s, 0.3 + 0.12 * strum)], head, 0.0, r), FoeArt.FLESH, 2.0)
	var neck: float = (e.aim.angle() if mode == &"chord" or mode == &"solo" else (-0.5 if s > 0.0 else PI + 0.5)) - (0.6 * s if sliding else 0.0)
	FoeArt.guitar(e, body + Vector2(0.05 * s, 0.2) * r, neck, r * 0.62, col, true, maxf(strum, e.tell * 0.8))
	var swing: float = -PI / 2.0 + s * TAU * e.tell * (2.0 if mode == &"wind_chord" else 0.4)
	var hand: Vector2 = body + (Vector2(-0.1 * s, 0.15 + 0.2 * sin(t * 40.0) * strum) * r if e.tell <= 0.0 else Vector2(0, -0.4) * r + Vector2.from_angle(swing) * r * 1.1)
	FoeKit.limb(e, [body + Vector2(-0.5 * s, -0.45) * r, (body + Vector2(-0.7 * s, 0.0) * r).lerp(hand, 0.4), hand], r * 0.16, r * 0.14, black)
	FoeKit.disc(e, hand, r * 0.16, FoeKit.CREAM, 3.0)
	return true
