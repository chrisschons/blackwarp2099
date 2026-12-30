@tool
class_name ClockworkBrain
extends BossBrain
## The Odd. A clock as big as the room, hanging in the middle of it. Its hands are blades, and they don't sweep: they tick. The long one jumps, the short one creeps, and each number
## they pass lights and goes off. On the hour the doors open and the cuckoos come out. Sometimes it goes backwards. The face is hard; the pendulum swinging under it isn't.

@export var shot: ProjectileDef
@export var cuckoo: EnemyDef
@export_range(50, 2000, 10, "suffix:px") var minute: float = 640.0
@export_range(50, 2000, 10, "suffix:px") var hour: float = 380.0
@export_range(0.05, 5, 0.05, "suffix:s") var tick: float = 0.62
@export_range(0, 1, 0.05) var face_takes: float = 0.4
@export_range(0, 2000, 10, "suffix:px") var pendulum: float = 430.0
@export_range(0, 30, 1) var most: int = 8


func attacks() -> Array[StringName]:
	return [&"ticks", &"cuckoo", &"numbers", &"rewind", &"gears"]


func draw_reach() -> float:
	return 900.0


func guard(_e: Enemy, dmg: float, _n: Vector2, _source: HitSource, status: bool) -> float:
	return dmg if status else dmg * face_takes


func start(e: Enemy, _combat: Combat) -> void:
	e.state.n = 0
	e.state.m = 0.0  # where the hands are, in twelfths of a turn
	e.state.h = 6.0
	e.state.m_to = 0.0
	e.state.h_to = 6.0
	e.state.beat = tick
	e.state.lit = []
	e.state.doors = 0.0
	e.state.bob = EnemyPart.make(e, 74.0, INF, _on_bob)
	e.state.swing = 0.0


## The pendulum: all of a hit goes to the clock.
func _on_bob(part: EnemyPart, dmg: float, n: Vector2, source: HitSource, status: bool) -> float:
	feel(part, dmg, n, source, status)
	return 0.001


static func dir_of(twelfths: float) -> Vector2:
	return Vector2.from_angle(twelfths * TAU / 12.0 - PI / 2.0)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	glide(e, combat.player.position + Vector2(cos(e.clock * 0.23) * 330.0, sin(e.clock * 0.31) * 180.0 - 90.0), delta, 1.0, 0.9)


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	e.state.n = 0
	e.state.next = 0.6
	if attack == &"cuckoo":
		for i: int in 3:
			Combat.current.after(i * 0.3, func() -> void: Sfx.play(&"block", e.position) if is_instance_valid(e) else null)
	go(e, attack, { &"ticks": 5.0, &"cuckoo": 2.6, &"numbers": 4.6, &"rewind": 4.0, &"gears": 3.0 }[attack])


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	idle(e, combat, delta * 0.55)
	var t: float = e.state.t
	e.state.next -= delta
	match mode:
		&"cuckoo":
			e.state.doors = move_toward(e.state.doors, 1.0 if t > 0.5 else 0.0, delta * 3.0)
			var out: Array = (e.state.get("birds", []) as Array).filter(func(b: Variant) -> bool: return is_instance_valid(b) and (b as Enemy).alive())
			if e.state.next <= 0.0 and int(e.state.n) < 4 and out.size() < most and t > 0.5:
				e.state.next = 0.35
				e.state.n = int(e.state.n) + 1
				var d: Vector2 = (combat.player.position - e.position).normalized().rotated(randf_range(-0.6, 0.6))
				out.append(spawn(e, cuckoo, e.position + Vector2(0, -0.45) * e.def.radius, d * 520.0))
			e.state.birds = out
		&"numbers":  # the twelve go off one after another, twice as fast each time round
			if e.state.next <= 0.0 and int(e.state.n) < 24:
				var n: int = e.state.n
				e.state.n = n + 1
				e.state.next = 0.2 if n < 12 else 0.1
				_light(e, n % 12)
		&"gears":  # thrown out along the floor and the air, big slow ones
			e.tell = clampf(1.0 - float(e.state.next) / 0.6, 0.0, 0.99)
			if e.state.next <= 0.0 and t > 0.4:
				e.state.next = 0.6
				e.state.n = int(e.state.n) + 1
				FoeKit.ring(e, shot, 12, 300.0, e.clock * 0.7)
				Sfx.play(&"release", e.position)
	if t <= 0.0:
		e.state.doors = 0.0
		rest(e)


func _light(e: Enemy, i: int) -> void:
	(e.state.lit as Array).append({ "i": i, "t": 0.75 })


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var mode: StringName = e.state.mode
	var back: float = -1.0 if mode == &"rewind" else 1.0
	e.state.beat = float(e.state.beat) - delta
	if e.state.beat <= 0.0:
		e.state.beat = tick * (0.7 if angry(e) else 1.0) * (0.55 if mode == &"rewind" else 1.0)
		if not e.confused():
			e.state.m_to = float(e.state.m_to) + back * (2.0 if mode == &"ticks" and int(e.state.n) % 3 == 2 else 1.0)
			e.state.h_to = float(e.state.h_to) - back * 0.34
			e.state.n = int(e.state.n) + 1 if mode == &"ticks" else e.state.n
			if posmod(roundi(e.state.m_to), 3) == 0:
				_light(e, posmod(roundi(e.state.m_to), 12))
			combat.add_shake(2.0)
			Sfx.play(&"block", e.position)
	var was: Vector2 = dir_of(e.state.m)
	e.state.m = lerpf(e.state.m, e.state.m_to, 1.0 - exp(-22.0 * delta))
	e.state.h = lerpf(e.state.h, e.state.h_to, 1.0 - exp(-22.0 * delta))
	e.state.swing = 0.75 * sin(e.clock * 1.7)
	var bob: Vector2 = e.position + Vector2(0, pendulum).rotated(e.state.swing)
	(e.state.bob as EnemyPart).position = bob
	if e.confused() or e.clock < 1.5:
		return
	piece_touch(e, combat, e.state.bob)
	var lo: float = e.def.radius * 0.9
	for d: Vector2 in [was, dir_of(e.state.m)]:
		FoeKit.hurt_line(combat, e.position + d * lo, e.position + d * minute, 15.0)
	FoeKit.hurt_line(combat, e.position + dir_of(e.state.h) * lo, e.position + dir_of(e.state.h) * hour, 22.0)
	var lit: Array = e.state.lit
	for i: int in range(lit.size() - 1, -1, -1):
		lit[i].t = float(lit[i].t) - delta
		if lit[i].t <= 0.0:
			var d: Vector2 = dir_of(lit[i].i)
			lit.remove_at(i)
			for k: int in 3:
				e.shoot(shot, d.rotated((k - 1) * 0.16) * (430.0 - 60.0 * absi(k - 1)), d * e.def.radius)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("bob"):
		return true
	var r: float = e.def.radius
	var brass: Color = FoeKit.blink(col, e.tell)
	for i: int in 3:  # gears behind
		var at: Vector2 = [Vector2(-0.95, -0.75), Vector2(1.0, -0.6), Vector2(0.9, 0.85)][i] * r
		var gr: float = r * [0.42, 0.34, 0.46][i]
		var a: float = t * [0.8, -1.1, 0.7][i] * (-1.0 if e.state.mode == &"rewind" else 1.0)
		var teeth: PackedVector2Array = []
		for j: int in 40:
			teeth.append(at + Vector2.from_angle(a + TAU * j / 40.0) * gr * (1.0 if j % 4 < 2 else 0.8))
		FoeKit.poly(e, teeth, brass.darkened(0.35), 5.0)
		e.draw_circle(at, gr * 0.3, FoeKit.INK)
	var bob: Vector2 = Vector2(0, pendulum).rotated(e.state.swing)  # the pendulum
	e.draw_line(Vector2(0, r * 0.8), bob, FoeKit.INK, 21.0)
	e.draw_line(Vector2(0, r * 0.8), bob, brass, 11.0)
	var hit: bool = (e.state.bob as EnemyPart).flash > 0.0 or e.flash > 0.0
	FoeKit.disc(e, bob, 74.0, Color.WHITE if hit else Color("#ff5f4f"), 7.0)
	FoeKit.eye(e, bob, 40.0, Combat.current.player.position - e.position - bob)
	FoeKit.poly(e, FoeArt.put([Vector2(0, -1.75), Vector2(1.05, -0.95), Vector2(-1.05, -0.95)], Vector2.ZERO, 0.0, r), Color("#7a4a2e"), 7.0)  # the roof
	var doors: float = e.state.doors
	var hole: Vector2 = Vector2(0, -1.22) * r
	FoeArt.box(e, hole, Vector2(0.26, 0.2) * r, FoeKit.INK, 0.0, 5.0)
	for s: float in [-1.0, 1.0]:
		FoeArt.box(e, hole + Vector2(s * (0.13 + 0.24 * doors), 0) * r, Vector2(0.13 * (1.0 - 0.55 * doors), 0.2) * r, Color("#c23a4e"), 0.0, 4.0)
	FoeKit.disc(e, Vector2.ZERO, r * 1.08, brass, 8.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.93, FoeKit.CREAM if e.flash <= 0.0 else Color.WHITE, 6.0)
	var font: Font = ThemeDB.fallback_font
	for i: int in 12:
		var at: Vector2 = dir_of(i) * r * 0.76
		var glow: float = 0.0
		for l: Dictionary in e.state.lit:
			if int(l.i) == i:
				glow = 1.0 - float(l.t) / 0.75
		if glow > 0.0:
			FoeKit.disc(e, at, r * (0.13 + 0.06 * glow), FoeKit.blink(Color("#ff5f4f"), glow), 4.0)
			e.draw_line(dir_of(i) * r, dir_of(i) * (r + 620.0), Color(1.0, 0.4, 0.3, 0.3 * glow), 9.0)
		e.draw_string(font, at + Vector2(-40, 13), str(12 if i == 0 else i), HORIZONTAL_ALIGNMENT_CENTER, 80, 38, FoeKit.INK)
	var look: Vector2 = Combat.current.player.position - e.position
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * 0.27, -0.2) * r, r * 0.16, look)
	e.draw_arc(Vector2(0, 0.42 * r), r * 0.26, PI + 0.4, TAU - 0.4, 12, FoeKit.INK, 9.0)
	for hand: Array in [[e.state.h, hour, 25.0, Color("#4f8dff")], [e.state.m, minute, 17.0, Color("#ff5f4f")]]:
		var d: Vector2 = dir_of(hand[0])
		var n: Vector2 = d.orthogonal() * float(hand[2])
		var next: Vector2 = dir_of(float(hand[0]) + (-1.0 if e.state.mode == &"rewind" else 1.0))
		if float(hand[1]) == minute:
			e.draw_line(next * r, next * minute, Color(1, 1, 1, 0.22), 5.0)
		FoeKit.poly(e, [-d * r * 0.2 - n * 0.6, d * float(hand[1]) * 0.75 - n, d * float(hand[1]), d * float(hand[1]) * 0.75 + n, -d * r * 0.2 + n * 0.6], hand[3], 6.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.1, brass, 5.0)
	return true
