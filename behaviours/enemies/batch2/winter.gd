@tool
class_name WinterBrain
extends BossBrain
## The Cold. An old giant, head, beard and two hands, the rest lost in snow. He breathes: a wide cone of white, and if you stand in it you go slow, then you're a block of ice. Then a hand
## comes for the block. He rains icicles, leaves walls of ice, and when he's angry a blizzard blows you about. The hands can be broken; they come back once.

@export var shot: ProjectileDef
@export_range(0, 1000, 10, "suffix:px") var above: float = 220.0
@export_range(1, 60, 1) var presses: int = 14
@export_range(0.05, 5, 0.05, "suffix:s") var freezes_in: float = 0.65
@export_range(0, 4000, 10, "suffix:px") var breath: float = 1000.0
@export_range(0, 3, 0.05, "suffix:rad") var cone: float = 0.42
@export_range(0.001, 1, 0.005) var hand_health: float = 0.11


func attacks() -> Array[StringName]:
	return [&"breathe", &"icicles", &"slap", &"wall", &"icicles"]


func draw_reach() -> float:
	return 1500.0


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for s: float in [-1.0, 1.0]:
		list.append({ "s": s, "p": e.position + Vector2(s * 330.0, 90.0), "gone": 0.0, "piece": _hand(e) })
	e.state.hands = list
	e.state.cold = 0.0
	e.state.mouth = 0.0


func _hand(e: Enemy) -> EnemyPart:
	return EnemyPart.make(e, 62.0, e.max_hp * hand_health, feel, burst_piece)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.5) * 460.0, -above), delta, 1.0, 1.4)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.state.next = 0.6
	var to: Vector2 = combat.player.position - e.position
	e.aim = to.normalized()
	if attack == &"slap":
		e.state.with = _free_hand(e, FoeArt.side_of(to))
		if e.state.with == null:
			attack = &"icicles"
	if attack == &"breathe":
		Sfx.play(&"charge", e.position)
	go(e, attack, { &"breathe": 3.6, &"icicles": 3.0, &"slap": 1.35, &"wall": 1.6 }[attack])


func _free_hand(e: Enemy, side: float) -> Variant:
	var best: Variant = null
	for h: Dictionary in e.state.hands:
		if piece_whole(h.piece) and (best == null or h.s == side):
			best = h
	return best


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var p: Player = combat.player
	var to: Vector2 = p.position - e.position
	e.state.next -= delta
	match mode:
		&"breathe":
			glide(e, e.position, delta)
			if t > 2.7:
				e.tell = clampf(1.0 - (t - 2.7) / 0.9, 0.001, 0.99)
				e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), 1.5 * delta))
				e.state.mouth = e.tell * 0.4
			else:
				e.tell = 0.0
				e.state.mouth = 1.0
				e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), (0.55 if not angry(e) else 0.85) * delta))
				if e.state.next <= 0.0:
					e.state.next = 0.35
					Sfx.play(&"enemy_shot", e.position)
				var clear: bool = FoeKit.beam_length(FoeKit.solids_of(e), e.position, to.normalized(), to.length()) >= to.length() - 30.0
				var inside: bool = clear and in_cone(to, e.aim, cone, breath) and not p.grip.held() and not e.confused()
				e.state.cold = clampf(float(e.state.cold) + delta * (1.0 if inside else -1.5), 0.0, freezes_in)
				if inside:
					p.webs.hold("winter", 0.15)
					if e.state.cold >= freezes_in and HeldLook.grab(e, HeldLook.Kind.ICE, presses, 4.0):
						e.state.cold = 0.0
						e.state.with = _free_hand(e, FoeArt.side_of(to))
						if e.state.with != null:
							go(e, &"slap", 1.6)
							return
		&"icicles":  # they show as marks above you, then fall
			idle(e, combat, delta * 0.6)
			e.state.mouth = 0.3
			if e.state.next <= 0.0 and t > 0.8:
				e.state.next = 0.17 if not angry(e) else 0.11
				var x: float = p.position.x + (randf_range(-620.0, 620.0) if int(e.state.n) % 4 != 0 else p.velocity.x * 0.7)
				e.state.n = int(e.state.n) + 1
				e.shoot(shot, Vector2(0, 640.0), Vector2(x, p.position.y - 560.0) - e.position)
		&"slap":  # a hand draws back, then right across where you are
			glide(e, e.position, delta)
			var h: Dictionary = e.state.with
			if not piece_whole(h.piece):
				rest(e)
				return
			if t > 0.45:
				e.tell = clampf(1.0 - (t - 0.45) / 0.9, 0.001, 0.99)
				h.p = toward(h.p, p.position + Vector2(float(h.s) * 330.0, -190.0), 7.0, delta)
				e.state.at = p.position + Vector2(-float(h.s) * 330.0, 130.0)
				e.state.from = h.p
			else:
				e.tell = 0.0
				var u: float = clampf(1.0 - t / 0.45, 0.0, 1.0)
				h.p = (e.state.from as Vector2).lerp(e.state.at, u * u)
				if (h.p as Vector2).distance_to(p.position) < 80.0 and p.grip.held_by(e):
					p.grip.let_go()
					combat.hurt_player(Vector2(-float(h.s), 0.3).normalized(), 2.0)
					p.dash(0.35, Vector2(-float(h.s), 0.35).normalized() * 1400.0)
					combat.add_shake(12.0)
					Sfx.play(&"ice_shatter", p.position)
		&"wall":  # a wall of ice with a hole in it, sliding across
			glide(e, e.position, delta)
			e.tell = clampf(1.0 - (t - 0.8) / 0.8, 0.001, 0.99) if t > 0.8 else 0.0
			if t <= 0.8 and int(e.state.n) == 0:
				e.state.n = 1
				var s: float = 1.0 if randf() < 0.5 else -1.0
				var gap: int = randi_range(2, 8)
				for i: int in 11:
					if absi(i - gap) > 1:
						FoeHazard.leave(e, FoeHazard.Kind.ICE, p.position + Vector2(s * 620.0, (i - 5) * 78.0), 44.0, 3.4, FoeArt.ICE, { "vel": Vector2(-s * 330.0, 0), "drag": 0.0, "arm": 0.5 })
				combat.add_shake(6.0)
				Sfx.play(&"ice_shatter", p.position)
	if t <= 0.0:
		rest(e)


## Is `to` inside a cone this way?
static func in_cone(to: Vector2, dir: Vector2, half: float, reach: float) -> bool:
	return to.length() < reach and absf(angle_difference(dir.angle(), to.angle())) < half


func always(e: Enemy, combat: Combat, delta: float) -> void:
	if e.state.mode != &"breathe" and e.state.mode != &"icicles":
		e.state.mouth = move_toward(e.state.mouth, 0.0, delta * 3.0)
	if angry(e) and not combat.player.grip.held() and not combat.player.dead:  # the blizzard
		e.state.wind = 95.0 * sin(e.clock * 0.7)
		combat.player.move_and_collide(Vector2(float(e.state.wind), 20.0 * sin(e.clock * 1.9)) * delta)
	for h: Dictionary in e.state.hands:
		if not piece_whole(h.piece):
			h.gone = float(h.gone) + delta
			if h.gone > 12.0 and not h.get("again", false):
				h.again = true
				h.piece = _hand(e)
				h.p = e.position
			continue
		if e.state.mode != &"slap" or e.state.with != h:
			h.p = toward(h.p, e.position + Vector2(float(h.s) * 340.0, 100.0 + 24.0 * sin(e.clock * 1.6 + float(h.s))), 4.0, delta)
		(h.piece as EnemyPart).position = h.p
		piece_touch(e, combat, h.piece)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var mode: StringName = e.state.get("mode", &"rest")
	if mode == &"breathe":
		var a: float = e.aim.angle()
		if e.tell > 0.0:
			e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(a - cone) * breath, Vector2.from_angle(a) * breath * 1.05, Vector2.from_angle(a + cone) * breath], Color(FoeArt.ICE, 0.08 + 0.14 * e.tell))
		else:
			e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(a - cone) * breath, Vector2.from_angle(a) * breath * 1.05, Vector2.from_angle(a + cone) * breath], Color(FoeArt.ICE, 0.4))
			for i: int in 34:
				var u: float = fmod(t * 1.5 + i * 0.137, 1.0)
				var d: Vector2 = Vector2.from_angle(a + cone * 0.95 * sin(i * 2.7)) * breath * u
				e.draw_circle(d, 8.0 + 34.0 * u, Color(1, 1, 1, 0.6 * (1.0 - u)))
	if angry(e):
		var w: float = e.state.get("wind", 0.0)
		for i: int in 40:  # snow, going with the wind
			var x: float = fposmod(i * 197.0 + t * w * 9.0, 2400.0) - 1200.0
			var y: float = fposmod(i * 311.0 + t * 260.0, 1500.0) - 600.0
			e.draw_line(Vector2(x, y), Vector2(x - w * 0.35, y - 14.0), Color(1, 1, 1, 0.65), 4.0)
	for i: int in 9:  # snow cloud he comes out of
		e.draw_circle(Vector2((i - 4) * r * 0.42, r * (0.95 + 0.12 * sin(t * 1.4 + i)) + absf(i - 4) * 4.0), r * (0.5 - 0.03 * absi(i - 4)), Color(col.lightened(0.45), 0.9))
	var white: Color = Color("#f4f8ff")
	var skin: Color = FoeKit.blink(col, e.tell)
	for s: float in [-1.0, 1.0]:  # antlers of ice
		FoeArt.shard(e, Vector2(s * 0.5, -0.8) * r, -PI / 2.0 + s * 0.75, r * 1.25, r * 0.22)
		FoeArt.shard(e, Vector2(s * 0.85, -1.15) * r, -PI / 2.0 + s * 0.15, r * 0.7, r * 0.16)
		FoeArt.shard(e, Vector2(s * 1.12, -1.38) * r, -PI / 2.0 + s * 0.1, r * 0.55, r * 0.14)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.85, 0.2), Vector2(-0.88, -0.5), Vector2(-0.5, -0.95), Vector2(0, -1.05), Vector2(0.5, -0.95), Vector2(0.88, -0.5), Vector2(0.85, 0.2), Vector2(0.5, 0.7), Vector2(-0.5, 0.7)], Vector2.ZERO, 0.0, r), skin, 7.0)
	for i: int in 9:  # the beard
		var x: float = (i - 4) * 0.2
		var long: float = r * (1.35 - 0.16 * absi(i - 4) + 0.06 * sin(t * 2.0 + i))
		FoeArt.leaf(e, Vector2(x * r, r * 0.12), PI / 2.0 - x * 0.25 + 0.07 * sin(t * 1.6 + i), long, r * 0.42, white.darkened(0.07 * (i % 2)))
	var mouth: float = e.state.get("mouth", 0.0)
	FoeKit.disc(e, Vector2(0, 0.35) * r, r * (0.12 + 0.22 * mouth), Color("#24406a"), 5.0)
	FoeKit.limb(e, [Vector2(-0.45, 0.22) * r, Vector2(0, 0.1) * r, Vector2(0.45, 0.22) * r], r * 0.12, r * 0.12, white, 4.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.13, -0.3), Vector2(0.13, -0.3), Vector2(0.24, 0.05), Vector2(0, 0.14), Vector2(-0.24, 0.05)], Vector2.ZERO, 0.0, r), skin.lightened(0.2), 4.0)
	var look: Vector2 = Combat.current.player.position - e.position
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * 0.42, -0.32) * r, r * 0.17, look, skin.darkened(0.2))
		FoeArt.leaf(e, Vector2(s * 0.12, -0.42) * r, -PI / 2.0 + s * (PI / 2.0 - 0.3 + 0.3 * e.tell), r * 0.85, r * 0.24, white)
	for h: Dictionary in e.state.get("hands", []):
		if not piece_whole(h.piece):
			continue
		var at: Vector2 = (h.p as Vector2) - e.position
		var s: float = h.s
		var c: Color = Color.WHITE if (h.piece as EnemyPart).flash > 0.0 else FoeKit.blink(col, e.tell if mode == &"slap" and e.state.get("with") == h else 0.0)
		for j: int in 4:
			FoeKit.limb(e, [at + Vector2(-s * 10.0, (j - 1.5) * 26.0), at + Vector2(-s * 62.0, (j - 1.5) * 31.0), at + Vector2(-s * 96.0, (j - 1.5) * 27.0 + 12.0)], 17.0, 12.0, c, 5.0)
		FoeKit.disc(e, at + Vector2(s * 12.0, 0), 58.0, c, 6.0)
		FoeKit.limb(e, [at + Vector2(0, -40), at + Vector2(-s * 26.0, -78)], 17.0, 13.0, c, 5.0)
		for j: int in 4:
			e.draw_circle(at + Vector2(s * (56.0 + 10.0 * (j % 2)), (j - 1.5) * 32.0), 24.0, white)
	return true
