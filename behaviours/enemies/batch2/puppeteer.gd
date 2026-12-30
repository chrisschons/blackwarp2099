@tool
class_name PuppeteerBrain
extends BossBrain
## The Odd. Two enormous hands from above, and four wooden soldiers on their strings. It walks them, swings them at you in long arcs, crosses them, makes them shoot. The
## strings can be cut (they're thin: hit the wooden control bar they hang from, or break the puppet). With no puppets left the hands want a new one, and there's you:
## caught, you're on the strings, and it plays you till you mash free.

@export var shot: ProjectileDef
@export_range(0.001, 1, 0.005) var puppet_health: float = 0.13
@export_range(1, 8, 1) var puppets: int = 4
@export_range(0, 2000, 10, "suffix:px") var above: float = 380.0
@export_range(50, 2000, 10, "suffix:px") var string: float = 330.0
@export_range(1, 60, 1) var presses: int = 13
@export_range(0, 1, 0.05) var hands_take: float = 0.4


func attacks() -> Array[StringName]:
	return [&"swing", &"volley", &"spin", &"drop"]


func draw_reach() -> float:
	return 2400.0


static func dolls(e: Enemy) -> Array:
	return (e.state.get("dolls", []) as Array).filter(func(d: Dictionary) -> bool: return piece_whole(d.piece))


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status or dolls(e).is_empty() else dmg * hands_take


func start(e: Enemy, _combat: Combat) -> void:
	var list: Array = []
	for i: int in puppets:
		list.append({ "i": i, "p": e.position + Vector2(0, string), "v": Vector2.ZERO, "long": string, "kick": 0.0, "piece": EnemyPart.make(e, 40.0, e.max_hp * puppet_health, feel, burst_piece) })
	e.state.dolls = list
	e.state.hands = [Vector2(-200, 0), Vector2(200, 0)]


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.7) * 260.0, -above), delta, 1.0, 1.8)
	_hands(e, [Vector2(-200, 20.0 * sin(e.clock * 2.0)), Vector2(200, 20.0 * cos(e.clock * 2.0))], delta, 5.0)


func _hands(e: Enemy, to: Array, delta: float, k: float) -> void:
	for i: int in 2:
		e.state.hands[i] = toward(e.state.hands[i], to[i], k, delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.next = 0.7
	e.state.n = 0
	if dolls(e).is_empty():
		attack = &"reach" if int(e.state.turn) % 3 != 2 else &"clap"
		e.state.at = combat.player.position
	go(e, attack, { &"swing": 4.0, &"volley": 3.0, &"spin": 3.4, &"drop": 2.2, &"reach": 1.5, &"clap": 1.3 }[attack])


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var p: Player = combat.player
	e.state.next -= delta
	var c: float = e.clock
	match mode:
		&"swing":  # both hands go side to side, the dolls after them
			glide(e, p.position + Vector2(0, -above), delta, 1.0)
			var w: float = 430.0 * sin((4.0 - t) * (2.6 if not angry(e) else 3.3))
			_hands(e, [Vector2(-160 + w, -40.0 * absf(sin(c * 2.6))), Vector2(160 + w, -40.0 * absf(sin(c * 2.6)))], delta, 14.0)
			e.tell = 0.4 if t > 3.5 else 0.0
		&"volley":
			idle(e, combat, delta)
			e.tell = clampf(1.0 - float(e.state.next) / 0.7, 0.0, 0.99) if int(e.state.n) == 0 else 0.0
			var left: Array = dolls(e)
			if e.state.next <= 0.0 and not left.is_empty():
				e.state.next = 0.55 / left.size()
				var d: Dictionary = left[int(e.state.n) % left.size()]
				e.state.n = int(e.state.n) + 1
				d.kick = 1.0
				var to: Vector2 = (p.position - (d.p as Vector2)).normalized()
				FoeKit.fan(e, shot, 3, 0.3, 430.0, to, (d.p as Vector2) - e.position + to * 40.0)
		&"spin":  # whirled round
			glide(e, p.position + Vector2(0, -above * 0.55), delta, 0.8)
			var fast: float = 5.5
			_hands(e, [Vector2.from_angle(c * fast) * 210.0, Vector2.from_angle(c * fast + PI) * 210.0], delta, 16.0)
			for d: Dictionary in dolls(e):
				d.v = (d.v as Vector2) + ((d.p as Vector2) - e.position).orthogonal().normalized() * -1500.0 * delta
		&"drop":  # up, then let go of all at once
			glide(e, p.position + Vector2(0, -above - 60.0), delta, 1.4)
			_hands(e, [Vector2(-230, -170 if t > 0.8 else 210), Vector2(230, -170 if t > 0.8 else 210)], delta, 9.0)
			e.tell = clampf(1.0 - (t - 0.8) / 1.4, 0.0, 0.99) if t > 0.8 else 0.0
			if t <= 0.55 and int(e.state.n) == 0:
				e.state.n = 1
				combat.add_shake(6.0)
				for d: Dictionary in dolls(e):
					SonicWave.sing(e, d.p, 0.0, PI, 420.0, 260.0, Color("#e08a3c"), { "lines": 2, "thick": 7.0 })
		&"reach":  # an open hand comes down for you
			glide(e, p.position + Vector2(0, -above * 0.8), delta, 1.2)
			e.tell = clampf(1.0 - (t - 0.5) / 1.0, 0.0, 0.99) if t > 0.5 else 0.0
			if t > 0.5:
				e.state.at = p.position + p.velocity * 0.1
				_hands(e, [Vector2(-90, -90), Vector2(230, -30)], delta, 8.0)
			else:
				_hands(e, [(e.state.at as Vector2) - e.position, Vector2(230, -30)], delta, 22.0)
				if (e.position + (e.state.hands[0] as Vector2)).distance_to(p.position) < 88.0 and p.grip.grab(e, presses, 6.0):
					Sfx.play(&"enemy_tell", p.position)
					e.state.next = 1.0
					go(e, &"play", 6.5)
					return
		&"play":  # you're the puppet
			if not p.grip.held_by(e):
				combat.fx.sparks(p.position, Color.WHITE, 16, 1.4)
				e.state.stun = 1.5
				rest(e)
				return
			idle(e, combat, delta * 0.0)
			var w: Vector2 = Vector2(sin(c * 3.1) * 300.0, sin(c * 6.2) * 70.0)
			_hands(e, [Vector2(-70, 0) + w, Vector2(70, 0) + w * 1.0], delta, 12.0)
			p.position = open_point(e, p.position.lerp(e.position + ((e.state.hands[0] as Vector2) + (e.state.hands[1] as Vector2)) * 0.5 + Vector2(-w.x * 0.25, 250.0), 1.0 - exp(-9.0 * delta)), 12.0)
			p.velocity = Vector2.ZERO
			if e.state.next <= 0.0:
				e.state.next = 1.6
				combat.hurt_player(Vector2.UP)
		&"clap":
			e.tell = clampf(1.0 - (t - 0.35) / 0.95, 0.0, 0.99) if t > 0.35 else 0.0
			if t > 0.6:
				e.state.at = toward(e.state.at, p.position, 8.0, delta)
			var gap: float = 360.0 if t > 0.35 else 46.0
			var mid: Vector2 = (e.state.at as Vector2) - e.position
			_hands(e, [mid - Vector2(gap, 0), mid + Vector2(gap, 0)], delta, 9.0 if t > 0.35 else 26.0)
			if t <= 0.2 and int(e.state.n) == 0:
				e.state.n = 1
				combat.add_shake(9.0)
				Sfx.play(&"block", e.state.at)
				FoeKit.ring(e, shot, 12, 360.0, 0.0, mid)
	if t <= 0.0:
		if p.grip.held_by(e):
			p.grip.let_go()
		rest(e)


## The dolls hang: springs along the strings, and gravity.
func always(e: Enemy, combat: Combat, delta: float) -> void:
	FoeKit.stunned(e, delta)
	for d: Dictionary in dolls(e):
		d.kick = move_toward(d.kick, 0.0, delta * 5.0)
		var peg: Vector2 = e.position + _peg(e, d.i)
		var long: float = float(d.long)
		var v: Vector2 = (d.v as Vector2) + Vector2(0, 1500.0) * delta
		var at: Vector2 = (d.p as Vector2) + v * delta
		var off: Vector2 = at - peg
		if off.length() > long:
			var n: Vector2 = off.normalized()
			at = peg + n * long
			v = (at - (d.p as Vector2)) / maxf(delta, 0.0001)
		d.v = (v * exp(-1.1 * delta)).limit_length(1500.0)
		d.p = at
		(d.piece as EnemyPart).position = at
		piece_touch(e, combat, d.piece)
	if not e.confused() and not combat.player.grip.held() and dolls(e).is_empty():
		for h: Vector2 in e.state.hands:
			if (e.position + h).distance_to(combat.player.position) < 52.0 and e.state.mode == &"clap":
				combat.hurt_player((combat.player.position - e.position - h).normalized())


func _peg(e: Enemy, i: int) -> Vector2:
	return (e.state.hands[i % 2] as Vector2) + Vector2(-58.0 if i < 2 else 58.0, 74.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("hands"):
		return true
	var mode: StringName = e.state.mode
	var alone: bool = dolls(e).is_empty()
	for d: Dictionary in dolls(e):
		var peg: Vector2 = _peg(e, d.i)
		var at: Vector2 = (d.p as Vector2) - e.position
		var a: float = clampf((peg - at).angle() + PI / 2.0, -1.2, 1.2) if absf(angle_difference((peg - at).angle(), -PI / 2.0)) < 1.2 else (peg - at).angle() + PI / 2.0
		for x: Vector2 in [Vector2(-34, -10), Vector2(34, -10), Vector2(0, -50)]:
			e.draw_line(peg + Vector2(x.x * 0.5, 0), at + x.rotated(a), Color.WHITE, 2.5)
		_doll(e, at, a, d, t)
	if mode == &"play":
		var p: Vector2 = Combat.current.player.position - e.position
		for i: int in 4:
			var h: Vector2 = e.state.hands[i % 2]
			e.draw_line(h + Vector2((i - 1.5) * 22.0, 60), p + Vector2((i - 1.5) * 14.0, -8), Color.WHITE, 3.0)
	for i: int in 2:
		var s: float = i * 2.0 - 1.0
		var h: Vector2 = e.state.hands[i]
		var wrist: Vector2 = h + Vector2(s * 40.0, -130.0)
		FoeKit.limb(e, [wrist + Vector2(s * 190.0, -900.0), wrist + Vector2(s * 70.0, -380.0), wrist], 64.0, 40.0, Color("#241c30"), 6.0)
		FoeArt.box(e, wrist + Vector2(0, 6), Vector2(52, 20), FoeKit.CREAM, 0.0, 5.0)
		var open: float = 1.0 if (mode == &"reach" and i == 0) or mode == &"clap" else 0.0
		var glove: Color = FoeKit.blink(col, e.tell)
		for j: int in 4:
			var x: float = (j - 1.5) * 27.0
			var curl: float = 5.0 * sin(t * 7.0 + j + i * 2.0)
			FoeKit.limb(e, [h + Vector2(x * 0.9, 20), h + Vector2(x * (1.25 + 0.5 * open), 62.0 + curl), h + Vector2(x * (1.1 + 1.0 * open), 102.0 + curl + 24.0 * open)], 16.0, 11.0, glove, 5.0)
		FoeKit.limb(e, [h + Vector2(-s * 38.0, -10), h + Vector2(-s * (74.0 + 22.0 * open), 26.0)], 17.0, 13.0, glove, 5.0)
		FoeKit.poly(e, FoeArt.put([Vector2(-0.8, -0.95), Vector2(0.8, -0.95), Vector2(1.0, 0.1), Vector2(0.75, 0.75), Vector2(-0.75, 0.75), Vector2(-1.0, 0.1)], h, 0.0, 60.0), glove, 6.0)
		FoeKit.eye(e, h + Vector2(0, -12), 27.0, Combat.current.player.position - e.position - h, glove.darkened(0.3))
		if not alone:  # the control bar
			e.draw_line(h + Vector2(-78, 74), h + Vector2(78, 74), FoeKit.INK, 21.0)
			e.draw_line(h + Vector2(-74, 74), h + Vector2(74, 74), Color("#b0703c"), 12.0)
	return true


func _doll(e: Enemy, at: Vector2, a: float, d: Dictionary, t: float) -> void:
	var wood: Color = Color.WHITE if (d.piece as EnemyPart).flash > 0.0 else Color("#d8a060")
	var coat: Color = Color.WHITE if (d.piece as EnemyPart).flash > 0.0 else [Color("#e8483c"), Color("#4f8dff"), Color("#4fae6a"), Color("#f2c23e")][int(d.i) % 4]
	var put: Callable = func(p: Vector2) -> Vector2: return at + p.rotated(a)
	var sway: float = 12.0 * sin(t * 6.0 + d.i)
	for s: float in [-1.0, 1.0]:
		FoeKit.limb(e, [put.call(Vector2(s * 12, 26)), put.call(Vector2(s * 15 + sway * 0.6, 50)), put.call(Vector2(s * 14 + sway, 74))], 8.0, 8.0, Color("#f2ece0"), 3.0)
		FoeKit.limb(e, [put.call(Vector2(s * 22, -14)), put.call(Vector2(s * 40, 2 + sway * 0.5)), put.call(Vector2(s * 38, -12))], 7.0, 7.0, coat, 3.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-22, -20), Vector2(22, -20), Vector2(17, 30), Vector2(-17, 30)], at, a), coat, 4.0)
	e.draw_line(put.call(Vector2(-16, -14)), put.call(Vector2(14, 24)), FoeKit.CREAM, 6.0)
	FoeKit.disc(e, put.call(Vector2(0, -34)), 17.0, wood, 4.0)
	FoeArt.box(e, put.call(Vector2(0, -58)), Vector2(14, 14), Color("#241c30"), a, 3.0)
	for s: float in [-1.0, 1.0]:
		e.draw_circle(put.call(Vector2(s * 7, -36)), 3.5, FoeKit.INK)
	e.draw_line(put.call(Vector2(-6, -25)), put.call(Vector2(6, -25)), FoeKit.INK, 4.0)
	var to: Vector2 = (Combat.current.player.position - e.position - at).normalized()
	e.draw_line(at + to * 8.0, at + to * (52.0 - 14.0 * float(d.kick)), FoeKit.INK, 12.0)
	e.draw_line(at + to * 8.0, at + to * (49.0 - 14.0 * float(d.kick)), FoeArt.STEEL_LIGHT, 5.0)
