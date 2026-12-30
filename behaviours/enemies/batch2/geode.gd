@tool
class_name GeodeBrain
extends BossBrain
## The Odd. A huge stone face. Shots chip its shell and nothing more, till the shell breaks: then it hangs there with its crystal heart out, the view goes right in, and you have a few seconds to
## punch it (Beast) as many times as it takes. Do it and a third of its life goes. Don't, and the shell grows back, thinner.
## Between: it drops on you, throws the stones that orbit it, and shuts its two hands on you.

@export var shot: ProjectileDef
## The shell, as a share of its health; how many punches; how long you get.
@export_range(0.01, 1, 0.01) var shell: float = 0.2
@export_range(1, 60, 1) var punches: int = 10
@export_range(1, 30, 0.5, "suffix:s") var open_for: float = 7.0
## Any other hit counts as this much of a punch.
@export_range(0, 1, 0.01) var other_hit: float = 0.12
@export_range(1, 10, 1) var rounds: int = 3
@export_range(0, 4000, 10, "suffix:px") var view_in: float = 520.0
@export_range(0, 1000, 10, "suffix:px") var above: float = 330.0


func attacks() -> Array[StringName]:
	return [&"stones", &"slam", &"clap", &"slam"]


func draw_reach() -> float:
	return 900.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.n = 0
	e.state.next = 0.0
	e.state.shell = 1.0
	e.state.count = 0.0
	e.state.punch = 0.0
	e.state.hands = [e.position + Vector2(-300, 60), e.position + Vector2(300, 60)]


## The shell takes hits; the heart counts punches. Its health only goes a whole round at a time.
func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, status: bool) -> float:
	if not e.state.has("shell"):
		return 0.0
	if e.state.get("blow", false):
		return dmg
	if e.state.mode == &"open":
		if status:
			return 0.0
		var beast: bool = source != null and source.breaks_shields
		if beast and e.clock - float(e.state.get("last", -1.0)) < 0.12:
			return 0.0  # (one swing, one punch)
		if beast:
			e.state.last = e.clock
			e.state.punch = 1.0
			e.state.side_hit = n
			Combat.current.add_shake(7.0)
			Combat.current.fx.sparks(e.position, e.def.color, 12, 1.6)
			Sfx.play(&"ice_shatter", e.position)
		e.state.count = float(e.state.count) + (1.0 if beast else other_hit)
		if e.state.count >= punches:
			_cracked.call_deferred(e)
		return 0.0001
	e.state.shell = float(e.state.shell) - dmg / (e.max_hp * shell)
	e.state.chip = 0.12
	return 0.0


func _cracked(e: Enemy) -> void:
	if not is_instance_valid(e) or not e.alive() or e.state.mode != &"open":
		return
	var combat: Combat = Combat.current
	combat.add_shake(18.0)
	combat.fx.ring(e.position, 420.0, e.def.color)
	combat.fx.sparks(e.position, Color.WHITE, 30, 2.4)
	_close(e)
	combat.player.dash(0.25, (combat.player.position - e.position).normalized() * 900.0)
	FoeKit.ring(e, shot, 14, 380.0, randf())
	e.state.blow = true  # (the one hit that goes through)
	combat.damage_enemy(e, e.max_hp / rounds + 1.0, Vector2.UP, 0.0, 0.0, 0.0, true, null, true)
	if is_instance_valid(e):
		e.state.blow = false


func _close(e: Enemy) -> void:
	e.state.shell = 1.0 if e.state.count >= punches else 0.5
	e.state.count = 0.0
	BossZoom.set_view(e, 0.0)
	rest(e)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.6) * 380.0, -above), delta, 1.0, 1.6)
	_hands(e, delta, 0.0)


func _hands(e: Enemy, delta: float, k: float) -> void:
	for i: int in 2:
		var s: float = i * 2.0 - 1.0
		e.state.hands[i] = toward(e.state.hands[i], e.position + Vector2(s * lerpf(290.0, 430.0, k), 70.0 + 26.0 * sin(e.clock * 2.0 + i * 2.0)), 5.0, delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.state.next = 0.7
	if attack == &"clap":
		e.state.at = combat.player.position
	go(e, attack, { &"stones": 2.6, &"slam": 1.1, &"clap": 1.5 }[attack])


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var t: float = e.state.t
	var p: Vector2 = combat.player.position
	e.state.next -= delta
	match mode:
		&"open":
			_hands(e, delta, 1.0)
			var room: float = 60.0 + e.def.radius
			if t > open_for - 0.6:  # it drops in beside you, level, so it's all in view
				var side: float = -FoeArt.side_of(p - e.position)
				e.position = toward(e.position, open_point(e, p + Vector2(side * room, 0), 40.0), 7.0, delta)
			elif p.distance_to(e.position) > room:  # and keeps you close while the view's in
				FoeKit.suck(combat, e.position, 420.0, INF, 1.0, delta)
			e.vel = Vector2.ZERO
			if t <= 0.0:
				FoeKit.ring(e, shot, 16, 420.0, 0.0)
				combat.add_shake(10.0)
				combat.player.dash(0.25, (p - e.position).normalized() * 1000.0)
				_close(e)
			return
		&"stones":
			idle(e, combat, delta)
			e.tell = clampf(1.0 - float(e.state.next) / 0.7, 0.0, 0.99) if int(e.state.n) == 0 else 0.0
			if e.state.next <= 0.0 and int(e.state.n) < 8:
				e.state.next = 0.22
				var a: float = e.clock * 1.2 + TAU * int(e.state.n) / 8.0
				var from: Vector2 = Vector2.from_angle(a) * e.def.radius * 1.6
				e.state.n = int(e.state.n) + 1
				e.shoot(shot, (p - e.position - from).normalized() * 480.0, from)
		&"slam":  # hangs over you, then falls
			_hands(e, delta, 0.0)
			e.tell = clampf(1.0 - t / 1.1, 0.001, 0.99)
			var want: Vector2 = Vector2(p.x, p.y - above)
			e.vel = ((want - e.position) * 4.0).limit_length(speed * 2.0) if e.tell < 0.7 else Vector2(0, -90)
			shift(e, e.vel * delta)
			if t <= 0.0:
				e.tell = 0.0
				e.state.to = e.position.y + above + 260.0
				go(e, &"fall", 0.7)
		&"fall":
			e.vel = Vector2(0, 1500.0)
			shift(e, e.vel * delta)
			for i: int in 2:
				e.state.hands[i] = toward(e.state.hands[i], e.position + Vector2((i * 2 - 1) * 230.0, -110.0), 12.0, delta)
			if t <= 0.0 or e.position.y >= float(e.state.to) or e.position.y >= Area.current(e).size.y - e.def.radius - 4.0:
				combat.add_shake(12.0)
				Sfx.play(&"beast_shockwave", e.position)
				for s: float in [0.0, PI]:
					SonicWave.sing(e, e.position + Vector2(0, 40), s, 0.42, 620.0, 1000.0, e.def.color, { "r": e.def.radius, "lines": 3, "thick": 13.0, "wobble": 14.0 })
				FoeKit.ring(e, shot, 10, 330.0, randf())
				e.vel = Vector2.ZERO
				go(e, &"down", 0.7)
		&"down":
			_hands(e, delta, 0.0)
			if t <= 0.0:
				rest(e)
			return
		&"clap":  # the hands go either side of you, then shut
			glide(e, p + Vector2(0, -above), delta, 0.5)
			if t > 0.65:
				e.state.at = toward(e.state.at, p, 6.0, delta)
				e.tell = clampf(1.0 - (t - 0.65) / 0.85, 0.001, 0.99)
			else:
				e.tell = 0.0
			var gap: float = 330.0 if t > 0.55 else lerpf(62.0, 330.0, clampf((t - 0.42) / 0.13, 0.0, 1.0))
			for i: int in 2:
				var s: float = i * 2.0 - 1.0
				e.state.hands[i] = toward(e.state.hands[i], (e.state.at as Vector2) + Vector2(s * gap, 0), 14.0 if t > 0.55 else 60.0, delta)
			if t <= 0.45 and int(e.state.n) == 0:
				e.state.n = 1
				combat.add_shake(9.0)
				Sfx.play(&"block", e.state.at)
				SonicWave.sing(e, e.state.at, PI / 2.0, 0.4, 480.0, 700.0, e.def.color, { "thick": 9.0 })
				SonicWave.sing(e, e.state.at, -PI / 2.0, 0.4, 480.0, 700.0, e.def.color, { "thick": 9.0 })
	if t <= 0.0 and e.state.mode == mode and mode in [&"stones", &"clap"]:
		rest(e)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.punch = move_toward(e.state.punch, 0.0, delta * 5.0)
	e.state.chip = maxf(0.0, float(e.state.get("chip", 0.0)) - delta)
	if e.state.shell <= 0.0 and e.state.mode != &"open":
		e.state.count = 0.0
		e.tell = 0.0
		combat.add_shake(14.0)
		combat.fx.sparks(e.position, FoeKit.CREAM, 26, 2.0)
		combat.bullets.cut_enemy_shots(func(_p: Vector2, _r: float) -> bool: return true, FoeKit.CREAM)
		Sfx.play(&"ice_shatter", e.position)
		BossZoom.set_view(e, view_in)
		go(e, &"open", open_for)
	if e.state.mode != &"open" and not e.confused():
		for h: Vector2 in e.state.hands:
			if h.distance_to(combat.player.position) < 66.0 + combat.player.radius():
				combat.hurt_player((combat.player.position - h).normalized())


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var mode: StringName = e.state.get("mode", &"rest")
	var open: bool = mode == &"open"
	var hurt: bool = float(e.state.get("chip", 0.0)) > 0.0
	var stone: Color = Color.WHITE if hurt else Color("#8a7f96")
	if mode == &"slam":
		e.draw_colored_polygon([Vector2(-r * 0.8, r * 0.5), Vector2(r * 0.8, r * 0.5), Vector2(r * 0.9, 900), Vector2(-r * 0.9, 900)], Color(col, 0.1 + 0.18 * e.tell))
	for i: int in 8:  # its orbiting stones
		if mode == &"stones" and i < int(e.state.n):
			continue
		var a: float = t * 1.2 + TAU * i / 8.0
		var p: Vector2 = Vector2.from_angle(a) * r * (1.6 if not open else 2.1)
		FoeKit.poly(e, FoeArt.put([Vector2(-1, -0.4), Vector2(-0.2, -0.9), Vector2(0.8, -0.6), Vector2(1, 0.3), Vector2(0.1, 0.9), Vector2(-0.8, 0.5)], p, a * 2.0, 17.0), stone.lerp(col, 0.4), 4.0)
	if open:
		var k: float = e.state.get("punch", 0.0)
		var off: Vector2 = (e.state.get("side_hit", Vector2.ZERO) as Vector2) * 16.0 * k + Vector2(sin(t * 60.0), cos(t * 50.0)) * 5.0 * k
		for i: int in 8:  # the shell, blown open
			var a: float = TAU * (i + 0.5) / 8.0
			FoeKit.poly(e, FoeArt.put([Vector2(-0.1, -0.36), Vector2(0.36, -0.28), Vector2(0.5, 0.05), Vector2(0.32, 0.34), Vector2(-0.12, 0.34), Vector2(-0.28, 0.0)], Vector2.from_angle(a) * r * (1.15 + 0.05 * sin(t * 3.0 + i)), a, r), Color("#8a7f96"), 6.0)
		for i: int in 11:
			FoeArt.shard(e, off, TAU * i / 11.0 + 0.2 * sin(i * 3.0), r * (0.72 + 0.16 * sin(i * 2.3) + 0.12 * k), r * 0.32, col.lerp(Color.WHITE, 0.25 * (i % 3) + 0.4 * k))
		FoeKit.disc(e, off, r * (0.36 + 0.05 * sin(t * 12.0) - 0.08 * k), Color.WHITE if k > 0.4 else Color("#ff4f8f"), 6.0)
		FoeKit.eye(e, off, r * 0.2, Combat.current.player.position - e.position)
		var done: float = clampf(float(e.state.count) / punches, 0.0, 1.0)
		var left: float = clampf(float(e.state.t) / open_for, 0.0, 1.0)
		e.draw_arc(Vector2.ZERO, r * 1.42, -PI / 2.0, -PI / 2.0 + TAU, 48, FoeKit.INK, 17.0)  # punches in, and time left
		e.draw_arc(Vector2.ZERO, r * 1.42, -PI / 2.0, -PI / 2.0 + TAU * maxf(0.001, done), 48, Color("#ffd447"), 10.0)
		e.draw_arc(Vector2.ZERO, r * 1.54, -PI / 2.0, -PI / 2.0 + TAU * maxf(0.001, left), 48, Color.WHITE, 4.0)
		var font: Font = ThemeDB.fallback_font
		if fmod(t, 0.5) < 0.36:
			for w: Array in [[14, FoeKit.INK], [0, Color("#ffd447")]]:
				if int(w[0]) > 0:
					e.draw_string_outline(font, Vector2(-120, -r * 1.72), "PUNCH IT!", HORIZONTAL_ALIGNMENT_CENTER, 240, 38, w[0], w[1])
				else:
					e.draw_string(font, Vector2(-120, -r * 1.72), "PUNCH IT!", HORIZONTAL_ALIGNMENT_CENTER, 240, 38, w[1])
	else:
		for i: int in 6:  # crystals out of the top
			FoeArt.shard(e, Vector2((i - 2.5) * 0.28, -0.6) * r, -PI / 2.0 + (i - 2.5) * 0.24, r * (0.75 + 0.2 * (i % 2)), r * 0.28, col.lerp(Color.WHITE, 0.15 * (i % 3)))
		FoeKit.poly(e, FoeArt.put([Vector2(-1.0, -0.35), Vector2(-0.72, -0.88), Vector2(0.0, -1.0), Vector2(0.76, -0.84), Vector2(1.0, -0.3), Vector2(0.92, 0.4), Vector2(0.55, 0.92), Vector2(-0.5, 0.95), Vector2(-0.94, 0.42)], Vector2.ZERO, 0.0, r), FoeKit.blink(stone, e.tell), 8.0)
		var look: Vector2 = Combat.current.player.position - e.position
		for s: float in [-1.0, 1.0]:
			FoeKit.eye(e, Vector2(s * 0.42, -0.14) * r, r * 0.22, look, Color("#5e556b"))
			FoeKit.poly(e, FoeArt.put([Vector2(-0.34, -0.12), Vector2(0.3, 0.06 + 0.1 * e.tell), Vector2(0.3, -0.16 + 0.1 * e.tell), Vector2(-0.3, -0.34)], Vector2(s * 0.42, -0.3) * r, 0.0, r, -s), Color("#6f657d"), 4.0)
		FoeKit.poly(e, FoeArt.put([Vector2(-0.45, 0.36), Vector2(0.45, 0.36), Vector2(0.38, 0.62), Vector2(-0.38, 0.62)], Vector2.ZERO, 0.0, r), FoeKit.INK, 4.0)
		for i: int in 5:
			e.draw_line(Vector2(-0.3 + i * 0.15, 0.36) * r, Vector2(-0.3 + i * 0.15, 0.62) * r, Color("#8a7f96"), 7.0)
		var gone: float = 1.0 - clampf(float(e.state.get("shell", 1.0)), 0.0, 1.0)
		for i: int in ceili(gone * 9.0):  # cracks, glowing
			var a: float = i * 2.39 + 0.6
			var line: PackedVector2Array = [Vector2.from_angle(a) * r * 0.92, Vector2.from_angle(a + 0.16) * r * 0.66, Vector2.from_angle(a - 0.1) * r * 0.46, Vector2.from_angle(a + 0.12) * r * 0.25]
			e.draw_polyline(line, FoeKit.INK, 12.0)
			e.draw_polyline(line, col.lightened(0.3), 5.0)
	for i: int in 2:
		if not e.state.has("hands"):
			break
		var s: float = i * 2.0 - 1.0
		var h: Vector2 = (e.state.hands[i] as Vector2) - e.position
		FoeKit.poly(e, FoeArt.put([Vector2(-0.8, -0.9), Vector2(0.5, -1.0), Vector2(0.95, -0.4), Vector2(1.0, 0.5), Vector2(0.5, 1.0), Vector2(-0.7, 0.9)], h, 0.0, 62.0, s), FoeKit.blink(Color("#8a7f96"), e.tell if mode == &"clap" else 0.0), 6.0)
		for j: int in 3:
			e.draw_line(h + Vector2(-s * 0.3, -0.5 + j * 0.5) * 62.0, h + Vector2(-s * 0.95, -0.5 + j * 0.5) * 62.0, FoeKit.INK, 6.0)
		FoeArt.shard(e, h + Vector2(s * 34.0, -20), -PI / 2.0 + s * 0.6, 56.0, 24.0, col)
	return true
