@tool
class_name IdolBrain
extends BossBrain
## A huge stone mask with two hands floating beside it. By turns a fist drops on you and sends shots out
## along the ground, both hands clap shut on where you are, and the fingers take aim. Below half
## health the mask cracks, and both fists drop, one after the other. Its hands can be hit too.

@export_range(0, 1000, 5, "suffix:px") var hand_radius: float = 66.0
## Where the hands float beside the mask.
@export var hands_at: Vector2 = Vector2(290, 70)
@export_range(0, 2000, 10, "suffix:px") var above: float = 295.0
@export var shot: ProjectileDef
@export_group("Slam")
@export_range(0, 5, 0.05, "suffix:s") var slam_tell: float = 0.95
@export_range(0, 5000, 10, "suffix:px/s") var slam_speed: float = 1900.0
## It lies there this long after: hit it.
@export_range(0, 5, 0.05, "suffix:s") var slam_rest: float = 0.9
@export_range(0, 40, 1) var slam_shots: int = 9
@export_group("Clap")
@export_range(0, 5, 0.05, "suffix:s") var clap_tell: float = 1.0
@export_range(0, 2000, 10, "suffix:px") var clap_reach: float = 430.0
@export_range(0, 5000, 10, "suffix:px/s") var clap_speed: float = 1700.0
@export_range(0, 60, 1) var clap_shots: int = 16
@export_group("Fingers")
@export_range(1, 20, 1) var volleys: int = 6
@export_range(0.05, 5, 0.05, "suffix:s") var volley_every: float = 0.42
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 380.0


func attacks() -> Array[StringName]:
	return [&"slam", &"fingers", &"clap"]


func draw_reach() -> float:
	return 1400.0


func start(e: Enemy, _combat: Combat) -> void:
	e.parts = [home_of(e, 0), home_of(e, 1)]
	e.part_radius = [hand_radius, hand_radius]
	e.state.hand = 0
	e.state.fist = [0.0, 0.0]


## Where hand i floats: 0 on its left, 1 on its right.
func home_of(e: Enemy, i: int) -> Vector2:
	var s: float = -1.0 if i == 0 else 1.0
	return e.position + Vector2(hands_at.x * s, hands_at.y + sin(e.clock * 1.9 + i * 2.0) * 22.0)


func _hand(e: Enemy, i: int, to: Vector2, rate: float, delta: float, fist: float = 0.0) -> void:
	var pts: PackedVector2Array = e.parts
	pts[i] = toward(pts[i], to, rate, delta)
	e.parts = pts
	e.state.fist[i] = move_toward(e.state.fist[i], fist, delta * 5.0)


func _float(e: Enemy, combat: Combat, delta: float, k: float = 1.0) -> void:
	glide(e, combat.player.position + Vector2(sin(e.clock * 0.7) * 260.0, -above), delta, k)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	_float(e, combat, delta)
	for i: int in 2:
		_hand(e, i, home_of(e, i), 5.0, delta)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	match attack:
		&"slam":
			e.state.slams = 2 if angry(e) else 1
			_raise(e, combat)
		&"fingers":
			e.state.n = volleys
			go(e, &"fingers", 0.7)
		&"clap":
			go(e, &"open", clap_tell)


## The hand nearer you goes up.
func _raise(e: Enemy, combat: Combat) -> void:
	var x: float = combat.player.position.x
	e.state.hand = 0 if absf(e.parts[0].x - x) < absf(e.parts[1].x - x) else 1
	go(e, &"raise", slam_tell)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var p: Vector2 = combat.player.position
	var t: float = e.state.t
	var h: int = e.state.hand
	if mode in [&"raise", &"drop", &"down"]:
		_float(e, combat, delta, 0.35)
		_hand(e, 1 - h, home_of(e, 1 - h), 5.0, delta)
	match mode:
		&"raise":  # over you, then still for a moment
			e.tell = clampf(1.0 - t / slam_tell, 0.001, 1.0)
			if e.tell < 0.78:
				e.state.over = p + Vector2(0, -330.0)
			_hand(e, h, e.state.over, 9.0, delta, 1.0)
			if t <= 0.0:
				e.tell = 0.0
				go(e, &"drop", 1.0)
		&"drop":
			var pts: PackedVector2Array = e.parts
			var solids: Solids = FoeKit.solids_of(e)
			var step: float = slam_speed * delta
			var hit: bool = false
			var foot: Vector2 = pts[h] + Vector2(0, hand_radius * 0.8)
			while step > 0.0 and not hit:  # (small steps, or it'd sink into the floor)
				foot.y += minf(step, 6.0)
				step -= 6.0
				# Out of any terrain it was raised into first: that isn't the ground under you.
				hit = solids != null and foot.y > p.y - 40.0 and solids.has_point_fast(foot)
			pts[h] = foot - Vector2(0, hand_radius * 0.8)
			e.parts = pts
			if hit or t <= 0.0:
				_landed(e, combat, foot)
				go(e, &"down", slam_rest * (rage if angry(e) else 1.0))
		&"down":
			if t <= 0.0:
				e.state.slams -= 1
				if e.state.slams > 0:
					_raise(e, combat)
				else:
					rest(e)
		&"open":  # a hand either side of you
			_float(e, combat, delta, 0.5)
			e.tell = clampf(1.0 - t / clap_tell, 0.001, 1.0)
			if e.tell < 0.75:
				e.state.over = p
			for i: int in 2:
				_hand(e, i, (e.state.over as Vector2) + Vector2(-clap_reach if i == 0 else clap_reach, 0), 8.0, delta)
			if t <= 0.0:
				e.tell = 0.0
				go(e, &"clap", 1.5)
		&"clap":
			var pts: PackedVector2Array = e.parts
			var mid: Vector2 = e.state.over
			for i: int in 2:
				pts[i] = pts[i].move_toward(mid + Vector2(-0.6 if i == 0 else 0.6, 0) * hand_radius, clap_speed * delta)
			e.parts = pts
			if pts[0].distance_to(pts[1]) < hand_radius * 1.3 or t <= 0.0:
				FoeKit.ring(e, shot, clap_shots, shot_speed * 0.85, randf() * TAU, mid - e.position)
				combat.fx.ring(mid, 150.0, e.def.color)
				combat.add_shake(8.0)
				Sfx.play(&"heavy_shockwave", mid)
				go(e, &"held", 0.45)
		&"held":
			if t <= 0.0:
				rest(e)
		&"fingers":  # one hand, then the other: five fingers, five shots
			_float(e, combat, delta, 0.5)
			var i: int = int(e.state.n) % 2
			for k: int in 2:
				_hand(e, k, home_of(e, k) + (Vector2(0, -60) if k == i else Vector2.ZERO), 7.0, delta)
			e.state.hand = i
			e.tell = clampf(1.0 - t / volley_every, 0.001, 1.0)
			if t <= 0.0:
				var from: Vector2 = e.parts[i]
				var dir: Vector2 = (p - from).normalized()
				FoeKit.fan(e, shot, 5, 0.85, shot_speed, dir, from + dir * hand_radius - e.position)
				e.state.n -= 1
				e.state.t = volley_every * (rage if angry(e) else 1.0)
				if e.state.n <= 0:
					rest(e)


## The fist is down: shots out along the ground both ways, and a few up.
func _landed(e: Enemy, combat: Combat, foot: Vector2) -> void:
	var from: Vector2 = foot + Vector2(0, -16) - e.position
	for s: float in [-1.0, 1.0]:
		for i: int in 3:
			e.shoot(shot, Vector2(s * shot_speed * (0.8 + 0.35 * i), 0), from + Vector2(s * hand_radius, 0))
	FoeKit.fan(e, shot, slam_shots, 2.4, shot_speed * 0.8, Vector2.UP, from + Vector2(0, -hand_radius))
	FoeKit.dirt(combat, foot + Vector2(0, -6), Vector2.UP, 18, 1.6)
	combat.fx.ring(foot, 130.0, e.def.color)
	combat.add_shake(9.0)
	Sfx.play(&"heavy_shockwave", foot)


func died(e: Enemy, combat: Combat) -> void:
	for p: Vector2 in e.parts:
		combat.fx.ring(p, hand_radius * 1.6, e.def.color)
		combat.fx.sparks(p, e.def.color, 12, 1.4)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("fist"):
		return true
	var gold: Color = Color("#f2b632")
	_mask(e, col, gold, t)
	var mode: StringName = e.state.mode
	for i: int in mini(2, e.parts.size()):
		var tells: bool = e.tell > 0.0 and (mode == &"open" or i == int(e.state.hand))
		var c: Color = FoeKit.blink(col, e.tell) if tells and mode != &"fingers" else col
		var turn: float = 0.0
		if mode in [&"open", &"clap", &"held"]:
			turn = PI / 2.0 if i == 0 else -PI / 2.0  # palms in
		_draw_hand(e, e.parts[i] - e.position, -1.0 if i == 0 else 1.0, turn, e.state.fist[i], c, gold if not (tells and mode == &"fingers") else gold.lerp(Color.WHITE, e.tell))
	e.draw_set_transform(Vector2.ZERO)
	if mode == &"raise":  # where it will come down
		var at: Vector2 = e.parts[int(e.state.hand)] - e.position
		e.draw_line(at + Vector2(0, hand_radius), at + Vector2(0, hand_radius + 700.0 * e.tell), Color(gold, 0.45 * e.tell), 10.0)
	return true


func _mask(e: Enemy, col: Color, gold: Color, t: float) -> void:
	var r: float = e.def.radius
	var dark: Color = col.darkened(0.35)
	for i: int in 7:  # the crown
		var a: float = -PI / 2.0 + (i - 3) * 0.36
		var d: Vector2 = Vector2.from_angle(a)
		var n: Vector2 = d.orthogonal() * r * 0.17
		FoeKit.poly(e, [d * r * 0.75 - n, d * r * (1.62 if i % 2 == 1 else 1.38), d * r * 0.75 + n], gold if i % 2 == 1 else dark, 4.0)
	for s: float in [-1.0, 1.0]:  # ears
		FoeKit.poly(e, [Vector2(s * r * 0.8, -r * 0.35), Vector2(s * r * 1.2, -r * 0.2), Vector2(s * r * 1.15, r * 0.4), Vector2(s * r * 0.75, r * 0.35)], dark, 4.0)
		FoeKit.disc(e, Vector2(s * r * 1.05, r * 0.55), r * 0.14, gold, 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.62, -r * 0.92), Vector2(r * 0.62, -r * 0.92), Vector2(r * 0.95, -r * 0.45), Vector2(r * 0.86, r * 0.5),
		Vector2(r * 0.42, r * 1.15), Vector2(-r * 0.42, r * 1.15), Vector2(-r * 0.86, r * 0.5), Vector2(-r * 0.95, -r * 0.45)], col, 6.0)
	var look: Vector2 = ((Combat.current.player.position if Combat.current != null else e.position) - e.position).limit_length(1.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, [Vector2(s * r * 0.12, -r * 0.42), Vector2(s * r * 0.82, -r * 0.62), Vector2(s * r * 0.78, -r * 0.42), Vector2(s * r * 0.14, -r * 0.2)], dark, 4.0)
		e.draw_colored_polygon([Vector2(s * r * 0.18, -r * 0.12), Vector2(s * r * 0.7, -r * 0.3), Vector2(s * r * 0.62, r * 0.08), Vector2(s * r * 0.3, r * 0.12)], FoeKit.INK)
		e.draw_circle(Vector2(s * r * 0.44, -r * 0.08) + look * r * 0.09, r * (0.09 + 0.05 * e.tell), gold.lerp(Color.WHITE, e.tell))
		e.draw_line(Vector2(s * r * 0.84, r * 0.2), Vector2(s * r * 0.5, r * 0.32), gold, 8.0)
	FoeKit.poly(e, [Vector2(-r * 0.1, -r * 0.3), Vector2(r * 0.1, -r * 0.3), Vector2(r * 0.22, r * 0.34), Vector2(-r * 0.22, r * 0.34)], dark, 4.0)
	var gape: float = r * (0.16 + 0.16 * e.tell + 0.02 * sin(t * 3.0))
	var lips: PackedVector2Array = [Vector2(-r * 0.46, r * 0.5), Vector2(r * 0.46, r * 0.5), Vector2(r * 0.34, r * 0.56 + gape), Vector2(-r * 0.34, r * 0.56 + gape)]
	e.draw_colored_polygon(lips, FoeKit.INK)
	for i: int in 4:
		var x: float = (i - 1.5) * r * 0.2
		e.draw_rect(Rect2(x - r * 0.07, r * 0.5, r * 0.14, r * 0.11), FoeKit.CREAM)
	if angry(e):  # cracked
		e.draw_polyline([Vector2(-r * 0.3, -r * 0.92), Vector2(-r * 0.12, -r * 0.62), Vector2(-r * 0.34, -r * 0.4), Vector2(-r * 0.2, 0), Vector2(-r * 0.55, r * 0.35), Vector2(-r * 0.5, r * 0.95)], FoeKit.INK, 7.0)
		e.draw_polyline([Vector2(-r * 0.34, -r * 0.4), Vector2(-r * 0.7, -r * 0.35), Vector2(-r * 0.92, -r * 0.1)], FoeKit.INK, 5.0)


## A hand, fingers down (turned by `turn`), closing as `fist` goes to 1. `s`: which side its thumb is on.
func _draw_hand(e: Enemy, q: Vector2, s: float, turn: float, fist: float, col: Color, tips: Color) -> void:
	var r: float = hand_radius
	e.draw_set_transform(q, turn)
	FoeKit.poly(e, [Vector2(-r * 0.5, -r * 1.25), Vector2(r * 0.5, -r * 1.25), Vector2(r * 0.62, -r * 0.85), Vector2(-r * 0.62, -r * 0.85)], tips, 4.0)  # a cuff
	var long: float = lerpf(1.0, 0.42, fist)
	for i: int in 4:
		var x: float = (i - 1.5) * r * 0.42
		var end: float = r * (0.45 + (0.95 if i == 1 or i == 2 else 0.75) * long)
		FoeKit.poly(e, [Vector2(x - r * 0.18, r * 0.2), Vector2(x + r * 0.18, r * 0.2), Vector2(x + r * 0.17, end), Vector2(x, end + r * 0.14), Vector2(x - r * 0.17, end)], col.darkened(0.12), 4.0)
		e.draw_circle(Vector2(x, end - r * 0.04), r * 0.1, tips)
	var side: float = -s  # thumbs on the inside
	FoeKit.poly(e, [Vector2(side * r * 0.6, -r * 0.5), Vector2(side * r * lerpf(1.25, 0.9, fist), r * 0.1), Vector2(side * r * lerpf(1.2, 0.55, fist), r * 0.5), Vector2(side * r * 0.6, r * 0.25)], col.darkened(0.12), 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.7, -r * 0.9), Vector2(r * 0.7, -r * 0.9), Vector2(r * 0.88, r * 0.1), Vector2(r * 0.75, r * 0.45), Vector2(-r * 0.75, r * 0.45), Vector2(-r * 0.88, r * 0.1)], col, 5.0)
	FoeKit.disc(e, Vector2(0, -r * 0.2), r * 0.26, tips, 4.0)
