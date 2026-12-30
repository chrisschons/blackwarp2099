@tool
class_name HeadlinerBrain
extends BossBrain
## The Loud. The band's singer: a skull the size of a house, in headphones, between two hanging stacks of speakers. It sings rings with a quiet part to slip through, the stacks
## answer each other across the stage, spotlights sweep up from below, and then everything goes quiet. That's the build. The drop takes the whole room, all
## but one narrow way. Blow both stacks and it sings alone, louder.

@export var shot: ProjectileDef
@export_range(0.001, 1, 0.005) var stack_health: float = 0.17
@export_range(0, 1, 0.05) var skull_takes: float = 0.45
@export_range(0, 1000, 10, "suffix:px") var wide: float = 330.0
@export_range(0, 1000, 10, "suffix:px") var above: float = 260.0


func attacks() -> Array[StringName]:
	return [&"sing", &"duel", &"lights", &"sing", &"drop"]


func draw_reach() -> float:
	return 2400.0


static func stacks_left(e: Enemy) -> Array:
	return (e.state.get("stacks", []) as Array).filter(func(s: Dictionary) -> bool: return piece_whole(s.piece))


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or stacks_left(e).is_empty() else dmg * skull_takes


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for s: float in [-1.0, 1.0]:
		list.append({ "s": s, "beat": 0.0, "at": Vector2(s * wide, 60.0), "piece": EnemyPart.make(e, 100.0, e.max_hp * stack_health, feel, burst_piece) })
	e.state.stacks = list
	e.state.lights = []
	e.state.jaw = 0.0


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.45) * 420.0, -above + 50.0 * sin(e.clock)), delta, 1.0, 1.4)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.next = 0.7
	e.state.n = 0
	match attack:
		&"lights":
			e.state.lights = []
			for i: int in 5 + (2 if angry(e) else 0):
				e.state.lights.append({ "x": combat.player.position.x + (i - 2.5) * 330.0, "ph": i * 1.3, "lean": 0.0 })
		&"drop":
			e.state.gap = randf() * TAU
			Sfx.play(&"charge", e.position)
	go(e, attack, { &"sing": 3.6, &"duel": 3.6, &"lights": 4.4, &"drop": 4.0 }[attack])


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var to: Vector2 = combat.player.position - e.position
	e.state.next -= delta
	match mode:
		&"sing":
			idle(e, combat, delta * 0.5)
			e.tell = clampf(1.0 - float(e.state.next) / 0.5, 0.0, 0.99)
			if e.state.next <= 0.0 and t > 0.3:
				e.state.next = 0.85 if not angry(e) else 0.62
				var n: int = e.state.n
				e.state.n = n + 1
				e.state.jaw = 1.0
				var g: float = to.angle() + [0.0, 0.7, -0.7, 0.35][n % 4]
				SonicWave.sing(e, _mouth(e), 0.0, PI, 340.0, 1300.0, e.def.color, { "r": 90.0, "lines": 4, "thick": 9.0, "wobble": 11.0, "pitch": 12.0, "holes": PackedFloat32Array([g, g + TAU / 3.0, g - TAU / 3.0]), "hole": 0.62 })
				Sfx.play(&"beast_shockwave", e.position)
		&"duel":  # left, right, left, right: narrow blasts from the stacks
			idle(e, combat, delta * 0.4)
			if e.state.next <= 0.0 and t > 0.2:
				e.state.next = 0.3
				var n: int = e.state.n
				e.state.n = n + 1
				var left: Array = stacks_left(e)
				if left.is_empty():
					FoeKit.fan(e, shot, 9, 1.8, 430.0, to.normalized().rotated(0.12 * sin(n * 2.0)), _mouth(e) - e.position)
					e.state.jaw = 1.0
				else:
					var s: Dictionary = left[n % left.size()]
					s.beat = 1.0
					var at: Vector2 = e.position + (s.at as Vector2)
					SonicWave.sing(e, at, (combat.player.position - at).angle(), 0.2, 620.0, 1300.0, Color("#7fe3ff") if float(s.s) < 0.0 else Color("#ffd447"), { "r": 70.0, "thick": 8.0, "pitch": 36.0, "wobble": 9.0 })
					Sfx.play(&"enemy_shot", at)
		&"lights":
			idle(e, combat, delta * 0.7)
			var on: float = clampf((3.4 - t) / 0.4, 0.0, 1.0)
			for l: Dictionary in e.state.lights:
				l.lean = 0.5 * sin(e.clock * 0.9 + float(l.ph))
				if on >= 1.0 and t > 0.25:
					var a: Vector2 = _light_foot(e, l)
					FoeKit.hurt_line(combat, a, a + Vector2.UP.rotated(l.lean) * 2300.0, 34.0)
		&"drop":
			var g: float = e.state.gap
			if t > 1.2:  # quiet: it breathes in, and the way through is lit
				e.vel *= exp(-3.0 * delta)
				e.tell = clampf(1.0 - (t - 1.2) / 2.8, 0.001, 0.99)
				FoeKit.suck(combat, e.position, 90.0, 1600.0, e.tell, delta)
			elif e.state.n == 0:
				e.state.n = 1
				e.tell = 0.0
				e.state.jaw = 1.6
				for i: int in 4:
					combat.after(i * 0.14, func() -> void:
						if is_instance_valid(e) and e.alive():
							SonicWave.sing(e, e.position, 0.0, PI, 900.0, 2400.0, [Color("#ff3f6e"), Color("#ff8a3c"), Color("#ffd447"), Color.WHITE][i], { "r": 120.0, "lines": 5, "thick": 14.0, "wobble": 20.0, "pitch": 9.0, "holes": PackedFloat32Array([g, g + PI]), "hole": 0.6 }))
				combat.add_shake(20.0)
				Sfx.play(&"beast_shockwave", e.position)
	if t <= 0.0:
		e.state.lights = []
		rest(e)


func _mouth(e: Enemy) -> Vector2:
	return e.position + Vector2(0, e.def.radius * 0.75)


func _light_foot(e: Enemy, l: Dictionary) -> Vector2:
	return Vector2(l.x, Combat.current.player.position.y + 1100.0) if Area.current(e) == null else Vector2(l.x, minf(Area.current(e).size.y, e.position.y + 1500.0))


func always(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.jaw = move_toward(e.state.jaw, 0.25 if e.state.mode == &"drop" and e.tell > 0.0 else 0.0, delta * 2.5)
	for s: Dictionary in stacks_left(e):
		s.beat = move_toward(s.beat, 0.0, delta * 4.0)
		s.at = Vector2(float(s.s) * wide - e.vel.x * 0.12, 60.0 + 16.0 * sin(e.clock * 2.0 + float(s.s)))
		(s.piece as EnemyPart).position = e.position + (s.at as Vector2)
		piece_touch(e, combat, s.piece)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var mode: StringName = e.state.get("mode", &"rest")
	var beat: float = 0.5 + 0.5 * sin(t * 8.0)
	if mode == &"lights":
		var on: float = clampf((3.4 - float(e.state.t)) / 0.4, 0.0, 1.0)
		var i: int = 0
		for l: Dictionary in e.state.lights:
			var a: Vector2 = _light_foot(e, l) - e.position
			var d: Vector2 = Vector2.UP.rotated(l.lean)
			var c: Color = [Color("#ff5fae"), Color("#7fe3ff"), Color("#ffd447")][i % 3]
			i += 1
			if on < 1.0:
				e.draw_line(a, a + d * 2300.0, Color(c, 0.3), 5.0)
			else:
				e.draw_colored_polygon([a - d.orthogonal() * 20.0, a + d.orthogonal() * 20.0, a + d * 2300.0 + d.orthogonal() * 48.0, a + d * 2300.0 - d.orthogonal() * 48.0], Color(c, 0.55))
				e.draw_line(a, a + d * 2300.0, Color(1, 1, 1, 0.75), 14.0)
	if mode == &"drop" and e.tell > 0.0:
		for k: int in 2:  # the way through
			var g: float = float(e.state.gap) + PI * k
			e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(g - 0.24) * 1500.0, Vector2.from_angle(g + 0.24) * 1500.0], Color(1, 1, 1, 0.1 + 0.16 * e.tell))
		for i: int in 5:
			var u: float = 1.0 - fmod(t * (0.8 + e.tell) + i * 0.2, 1.0)
			e.draw_arc(Vector2.ZERO, r + 620.0 * u, 0.0, TAU, 40, Color(col, 0.7 * (1.0 - u)), 7.0)
	for s: Dictionary in e.state.get("stacks", []):
		if not piece_whole(s.piece):
			continue
		var at: Vector2 = s.at
		for x: float in [-50.0, 50.0]:  # chains
			e.draw_line(at + Vector2(x, -150), Vector2(float(s.s) * r * 0.9 + x * 0.3, -r * 0.7), FoeKit.INK, 9.0)
			e.draw_line(at + Vector2(x, -150), Vector2(float(s.s) * r * 0.9 + x * 0.3, -r * 0.7), FoeArt.STEEL_LIGHT, 4.0)
		var lit: Color = Color.WHITE if (s.piece as EnemyPart).flash > 0.0 else FoeArt.AMP
		for k: int in 3:
			FoeArt.cabinet(e, at + Vector2(float(s.s) * -6.0 * (k - 1), (k - 1) * 104.0), Vector2(78, 50), Color("#7fe3ff") if float(s.s) < 0.0 else Color("#ffd447"), maxf(s.beat, 0.25 * beat), 0.0, lit)
	var jaw: float = float(e.state.get("jaw", 0.0)) * r * 0.42
	var bone: Color = FoeKit.CREAM if e.flash <= 0.0 else Color.WHITE
	# a mohawk
	for i: int in 7:
		var a: float = -PI / 2.0 + (i - 3) * 0.16
		FoeArt.leaf(e, Vector2.from_angle(a) * r * 0.8, a + 0.08 * sin(t * 7.0 + i), r * (0.85 + 0.2 * beat - 0.05 * absi(i - 3)), r * 0.36, col.darkened(0.12 * (i % 2)))
	FoeKit.poly(e, FoeArt.put([Vector2(-0.52, 0.55), Vector2(0.52, 0.55), Vector2(0.44, 1.05), Vector2(0.2, 1.2), Vector2(-0.2, 1.2), Vector2(-0.44, 1.05)], Vector2(0, jaw), 0.0, r), bone.darkened(0.1), 7.0)
	if jaw > 4.0:
		FoeKit.poly(e, [Vector2(-0.42, 0.62) * r, Vector2(0.42, 0.62) * r, Vector2(0.36 * r, 0.78 * r + jaw), Vector2(-0.36 * r, 0.78 * r + jaw)], Color("#7a1f3a"), 4.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.6, 0.68), Vector2(-0.72, 0.35), Vector2(-1.0, 0.1), Vector2(-1.0, -0.45), Vector2(-0.7, -0.88), Vector2(-0.25, -1.05), Vector2(0.25, -1.05), Vector2(0.7, -0.88), Vector2(1.0, -0.45), Vector2(1.0, 0.1), Vector2(0.72, 0.35), Vector2(0.6, 0.68)], Vector2.ZERO, 0.0, r), bone, 7.0)
	for i: int in 6:
		for up: bool in [true, false]:
			var x: float = (-0.42 + i * 0.168) * r
			e.draw_line(Vector2(x, 0.5 * r if up else 0.74 * r + jaw), Vector2(x, 0.68 * r if up else 0.62 * r + jaw), FoeKit.INK, 6.0)
	var look: Vector2 = (Combat.current.player.position - e.position).limit_length(r * 0.1)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, FoeArt.put([Vector2(-0.32, -0.12), Vector2(0.26, -0.28 + 0.12 * e.tell), Vector2(0.32, 0.12), Vector2(0.0, 0.28), Vector2(-0.28, 0.2)], Vector2(s * 0.44, -0.12) * r, 0.0, r, s), FoeKit.INK, 4.0)
		FoeKit.disc(e, Vector2(s * 0.44, -0.08) * r + look, r * (0.1 + 0.06 * beat), FoeKit.blink(col, e.tell), 4.0)
		FoeKit.disc(e, Vector2(s * 1.04, -0.2) * r, r * 0.34, FoeArt.AMP, 7.0)
		FoeArt.cone(e, Vector2(s * 1.04, -0.2) * r, r * 0.24, col, beat)
	e.draw_arc(Vector2(0, -0.2) * r, r * 1.12, -PI + 0.3, -0.3, 24, FoeKit.INK, 28.0)
	e.draw_arc(Vector2(0, -0.2) * r, r * 1.12, -PI + 0.3, -0.3, 24, col, 16.0)
	FoeKit.poly(e, FoeArt.put([Vector2(0, -0.14), Vector2(0.1, 0.12), Vector2(-0.1, 0.12)], Vector2(0, 0.28) * r, 0.0, r), FoeKit.INK, 2.0)
	return true
