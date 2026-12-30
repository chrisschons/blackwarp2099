@tool
class_name ChoirBrain
extends BossBrain
## The Loud. A conductor no bigger than you, and five huge heads that sing when it points. Each has one note and one way of singing it: down, across, in rings, in a
## fan, in a slow held beam. It conducts them one at a time, then in a round, then all together. Shoot a head and it's quiet for good; the piece goes on with who's left. While any sing, the conductor can't be
## hurt.

@export var shot: ProjectileDef
@export_range(0.001, 1, 0.005) var head_health: float = 0.13
@export_range(0, 2000, 10, "suffix:px") var arc: float = 470.0

const VOICES: Array[Color] = [Color("#7a5cff"), Color("#4f8dff"), Color("#4fd0a8"), Color("#ffd447"), Color("#ff5fae")]


func attacks() -> Array[StringName]:
	return [&"solo", &"round", &"tutti"]


func draw_reach() -> float:
	return 2600.0


static func heads_left(e: Enemy) -> Array:
	return (e.state.get("heads", []) as Array).filter(func(h: Dictionary) -> bool: return piece_whole(h.piece))


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or heads_left(e).is_empty() else 0.0


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for i: int in 5:
		list.append({ "i": i, "p": e.position, "sing": 0.0, "wind": 0.0, "hold": 0.0, "a": PI / 2.0, "piece": EnemyPart.make(e, 72.0, e.max_hp * head_health, feel, burst_piece) })
	e.state.heads = list
	e.state.baton = 0.0


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	if heads_left(e).is_empty():  # alone, it runs
		var off: Vector2 = (e.position - combat.player.position).normalized()
		glide(e, combat.player.position + off.rotated(0.8) * 480.0, delta, 1.8, 4.0)
	else:
		glide(e, combat.player.position + Vector2(sin(e.clock * 0.4) * 240.0, -235.0), delta, 1.0, 1.6)


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	if heads_left(e).is_empty():
		attack = &"panic"
	e.state.next = 0.2
	e.state.n = 0
	go(e, attack, { &"solo": 5.0, &"round": 5.0, &"tutti": 3.6, &"panic": 2.2 }[attack])


## Points at a head: it draws breath, and sings half a second later.
func _cue(e: Enemy, h: Dictionary, wait: float = 0.6) -> void:
	h.wind = wait
	h.of = wait
	e.state.point = h.p


func _sing(e: Enemy, combat: Combat, h: Dictionary) -> void:
	h.sing = 1.0
	var at: Vector2 = h.p
	var to: Vector2 = combat.player.position - at
	var c: Color = VOICES[h.i]
	match int(h.i):
		0:  # bass: straight down, wide and slow
			SonicWave.sing(e, at, PI / 2.0, 0.5, 280.0, 1500.0, c, { "r": 60.0, "lines": 6, "thick": 12.0, "pitch": 5.0, "wobble": 16.0 })
		1:  # tenor: a hard narrow one at you
			SonicWave.sing(e, at, to.angle(), 0.14, 720.0, 1600.0, c, { "r": 60.0, "lines": 4, "thick": 8.0, "pitch": 40.0 })
		2:  # alto: a ring with gaps
			var a: float = to.angle() + 0.4
			SonicWave.sing(e, at, 0.0, PI, 330.0, 1100.0, c, { "r": 60.0, "lines": 2, "thick": 7.0, "holes": PackedFloat32Array([a, a + TAU / 5.0, a + TAU * 0.4, a - TAU / 5.0, a - TAU * 0.4]), "hole": 0.55 })
		3:  # mezzo: notes
			FoeKit.fan(e, shot, 9, 1.5, 380.0, to.normalized(), at - e.position)
		4:  # soprano: one long held note, a beam
			h.hold = 1.0
			h.a = to.angle() - 0.35
	Sfx.play(&"beast_shockwave" if int(h.i) < 2 else &"enemy_shot", at)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	idle(e, combat, delta * 0.5)
	var t: float = e.state.t
	e.state.next -= delta
	var left: Array = heads_left(e)
	if e.state.next <= 0.0 and t > 0.8 and (mode == &"panic" or not left.is_empty()):
		var n: int = e.state.n
		e.state.n = n + 1
		e.state.baton = 1.0
		match mode:
			&"solo":
				e.state.next = 1.0
				_cue(e, left[(n * 2 + int(e.state.turn)) % left.size()], 0.7)
			&"round":  # one after another, along the row, back again
				e.state.next = 0.38
				_cue(e, left[n % left.size()])
			&"tutti":
				e.state.next = 1.7
				for h: Dictionary in left:
					_cue(e, h, 1.0)
			&"panic":
				e.state.next = 0.35
				FoeKit.fan(e, shot, 5, 0.9, 420.0, (combat.player.position - e.position).normalized())
	if t <= 0.0:
		rest(e)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.baton = move_toward(e.state.baton, 0.0, delta * 3.0)
	for h: Dictionary in heads_left(e):
		var u: float = (int(h.i) - 2) / 2.0
		h.p = toward(h.p, e.position + Vector2(u * arc * 1.45, -215.0 + 250.0 * u * u + 18.0 * sin(e.clock * 1.4 + float(h.i))), 3.0, delta)
		h.sing = move_toward(h.sing, 0.0, delta * 1.6)
		if h.wind > 0.0:
			h.wind = float(h.wind) - delta
			if h.wind <= 0.0:
				_sing(e, combat, h)
		if h.hold > 0.0:
			h.hold = float(h.hold) - delta
			h.sing = 1.0
			h.a = float(h.a) + 0.7 * delta
			var d: Vector2 = Vector2.from_angle(h.a)
			h.far = FoeKit.beam_length(FoeKit.solids_of(e), h.p, d, 1700.0)
			if not e.confused():
				FoeKit.hurt_line(combat, h.p, (h.p as Vector2) + d * float(h.far), 13.0)
		(h.piece as EnemyPart).position = h.p
		piece_touch(e, combat, h.piece)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for h: Dictionary in e.state.get("heads", []):
		if not piece_whole(h.piece):
			continue
		var at: Vector2 = (h.p as Vector2) - e.position
		var c: Color = VOICES[h.i]
		var k: float = 1.0 - clampf(float(h.wind) / float(h.get("of", 1.0)), 0.0, 1.0) if h.wind > 0.0 else 0.0
		var skin: Color = Color.WHITE if (h.piece as EnemyPart).flash > 0.0 else FoeKit.CREAM
		if h.hold > 0.0:
			FoeKit.beam(e, at + Vector2(0, 30), at + Vector2.from_angle(h.a) * float(h.get("far", 800.0)), 24.0, c, t)
		elif int(h.i) == 4 and k > 0.0:
			FoeKit.aim_line(e, at, at + (Combat.current.player.position - (h.p as Vector2)).normalized().rotated(-0.35) * 900.0, k, c)
		var fat: float = [1.18, 1.0, 1.05, 0.95, 0.86][h.i]
		# hood, face, mouth
		FoeKit.poly(e, FoeArt.put([Vector2(0, -1.35), Vector2(0.75, -0.85), Vector2(1.08, 0.1), Vector2(0.9, 1.05), Vector2(0.45, 1.5 + 0.1 * sin(t * 2.0 + h.i)), Vector2(0, 1.2), Vector2(-0.45, 1.5 + 0.1 * cos(t * 2.0 + h.i)), Vector2(-0.9, 1.05), Vector2(-1.08, 0.1), Vector2(-0.75, -0.85)], at, 0.06 * sin(t * 1.4 + h.i), 78.0 * fat), FoeKit.blink(c, k), 6.0)
		FoeKit.poly(e, FoeArt.put([Vector2(0, -0.85), Vector2(0.55, -0.55), Vector2(0.68, 0.1), Vector2(0.42, 0.8), Vector2(-0.42, 0.8), Vector2(-0.68, 0.1), Vector2(-0.55, -0.55)], at, 0.06 * sin(t * 1.4 + h.i), 78.0 * fat), skin, 5.0)
		var wide: float = 9.0 + 9.0 * k + 26.0 * float(h.sing)
		e.draw_set_transform(at + Vector2(0, 32), 0.0, Vector2(0.75, 1.0))
		FoeKit.disc(e, Vector2.ZERO, wide * fat, Color("#5a1f3a"), 4.0)
		e.draw_set_transform(Vector2.ZERO)
		for s: float in [-1.0, 1.0]:  # shut eyes; open when it's drawing breath
			var p: Vector2 = at + Vector2(s * 25.0, -14.0) * fat
			if k > 0.0:
				FoeKit.eye(e, p, 12.0, Combat.current.player.position - (h.p as Vector2))
			else:
				e.draw_arc(p, 12.0, 0.3, PI - 0.3, 8, FoeKit.INK, 5.0)
			e.draw_line(p + Vector2(-10, -20 - 8.0 * float(h.sing)), p + Vector2(10, -20 - 8.0 * float(h.sing)), FoeKit.INK, 5.0)
	var s: float = 1.0 if Combat.current.player.position.x > e.position.x else -1.0
	if not heads_left(e).is_empty():  # the shield
		for i: int in 5:
			e.draw_line(Vector2(-r * 2.1, (i - 2) * 9.0 + 6.0 * sin(t * 4.0)), Vector2(r * 2.1, (i - 2) * 9.0 - 6.0 * sin(t * 4.0)), Color(1, 1, 1, 0.35), 2.0)
		e.draw_arc(Vector2.ZERO, r * 2.1, 0.0, TAU, 32, Color(col.lightened(0.4), 0.6), 5.0)
	var baton: float = e.state.get("baton", 0.0)
	for x: float in [-0.35, 0.35]:  # tails
		FoeArt.leaf(e, Vector2(-0.15 * s, 0.1) * r, PI / 2.0 + s * (0.5 + x) + 0.15 * sin(t * 5.0), r * 1.9, r * 0.6, Color("#241c30"))
	FoeArt.trooper(e, Vector2.ZERO, r, s, Color("#3a2f4a") if e.flash <= 0.0 else Color.WHITE, FoeKit.CREAM, t, false)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.2, -0.45), Vector2(0.25, -0.45), Vector2(0.05, 0.1)], Vector2(0.1 * s, 0) * r, 0.0, r), FoeKit.CREAM, 2.0)
	for i: int in 5:
		FoeArt.leaf(e, Vector2(-0.05 * s, -1.1) * r, -PI / 2.0 - s * (0.2 + i * 0.35) + 0.2 * baton * sin(t * 30.0 + i), r * 0.8, r * 0.3, Color.WHITE)
	var hand: Vector2 = Vector2(1.1 * s, -0.5 - 0.7 * baton + 0.15 * sin(t * 6.0)) * r
	FoeKit.limb(e, [Vector2(0.4 * s, -0.25) * r, hand], r * 0.16, r * 0.12, Color("#3a2f4a"))
	var point: Vector2 = ((e.state.get("point", e.position + Vector2(s, -1) * 100.0) as Vector2) - e.position).normalized()
	e.draw_line(hand, hand + point * r * 1.6, FoeKit.INK, 8.0)
	e.draw_line(hand, hand + point * r * 1.55, Color.WHITE, 4.0)
	return true
