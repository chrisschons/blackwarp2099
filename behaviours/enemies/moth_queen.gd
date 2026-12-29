@tool
class_name MothQueenBrain
extends BossBrain
## A giant moth. By turns she beats out curtains of scales with a way through each, swoops across you
## leaving scales hanging in the air, lays fat little larvae that come after you (kill them before they burst and
## web you: LarvaBrain), and blows a gale that pushes you back and carries more scales.
## Her wings can be hit; the spots on them open before she does anything.

@export var scale_shot: ProjectileDef
## What she leaves hanging on a swoop.
@export var dust_shot: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 430.0
@export_group("Brood")
@export var larva: EnemyDef
@export_range(0, 20, 1) var brood: int = 3
@export_range(0, 20, 1) var brood_angry: int = 5
## No more than this many of them at once.
@export_range(0, 40, 1) var brood_most: int = 8
@export_range(0.05, 5, 0.05, "suffix:s") var lays_every: float = 0.4
@export_group("Curtains")
@export_range(1, 20, 1) var beats: int = 4
@export_range(0.1, 5, 0.05, "suffix:s") var beat_every: float = 0.7
@export_range(1, 60, 1) var curtain: int = 19
@export_range(0, 20, 1) var gap: int = 4
@export_range(0, 6.28, 0.05, "suffix:rad") var curtain_arc: float = 2.6
@export_range(0, 2000, 10, "suffix:px/s") var curtain_speed: float = 270.0
@export_group("Swoop")
@export_range(0, 5, 0.05, "suffix:s") var swoop_tell: float = 0.8
@export_range(0, 5, 0.05, "suffix:s") var swoop_time: float = 1.0
@export_range(0, 5000, 10, "suffix:px/s") var swoop_speed: float = 1350.0
@export_range(0.01, 1, 0.01, "suffix:s") var dust_every: float = 0.06
@export_group("Gale")
@export_range(0, 5, 0.05, "suffix:s") var gale_tell: float = 0.9
@export_range(0, 10, 0.05, "suffix:s") var gale_time: float = 2.6
@export_range(0, 2000, 10, "suffix:px/s") var gale_push: float = 230.0
@export_range(0.01, 1, 0.01, "suffix:s") var gale_every: float = 0.11
@export_range(0, 2000, 10, "suffix:px/s") var gale_speed: float = 560.0


func attacks() -> Array[StringName]:
	return [&"curtains", &"brood", &"swoop", &"gale", &"swoop"]


func draw_reach() -> float:
	return 1100.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.flap = 0.0
	e.state.open = 0.0
	var r: float = e.def.radius
	e.part_radius = [r * 0.95, r * 0.95, r * 0.7, r * 0.7]
	_wings(e)


func begin(e: Enemy, combat: Combat, attack: StringName) -> void:
	match attack:
		&"curtains":
			e.state.n = beats + (2 if angry(e) else 0)
			e.state.way = randf_range(0.25, 0.75)
			go(e, &"curtains", beat_every)
		&"swoop":
			e.state.again = angry(e)
			_aim_swoop(e, combat)
		&"brood":
			e.state.n = brood_angry if angry(e) else brood
			go(e, &"brood", 0.7)
		&"gale":
			go(e, &"breathe", gale_tell)


func _aim_swoop(e: Enemy, combat: Combat) -> void:
	e.state.dir = (combat.player.position - e.position).normalized()
	go(e, &"poise", swoop_tell)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.beat = 5.5
	var x: float = sin(e.clock * 0.8) * 420.0
	glide(e, combat.player.position + Vector2(x, -keep * 0.75 + sin(e.clock * 1.6) * 90.0), delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var p: Vector2 = combat.player.position
	var t: float = e.state.t
	match mode:
		&"curtains":  # a beat down of the wings, a curtain of scales
			glide(e, p + (e.position - p).normalized() * keep, delta, 0.5)
			e.tell = clampf(1.0 - t / beat_every, 0.001, 1.0)
			e.state.beat = 0.0
			e.state.flap = lerpf(PI * 0.5, -PI * 0.5, 1.0 - pow(1.0 - e.tell, 3.0)) if e.tell > 0.6 else lerpf(-PI * 0.5, PI * 0.5, e.tell / 0.6)
			if t <= 0.0:
				_curtain(e, p)
				e.state.n -= 1
				e.state.t = beat_every * (0.8 if angry(e) else 1.0)
				if e.state.n <= 0:
					rest(e)
		&"brood":  # she curls up and drops them one by one
			glide(e, p + Vector2(sin(e.clock) * 200.0, -keep * 0.8), delta, 0.4)
			e.state.beat = 14.0
			e.tell = clampf(1.0 - t / lays_every, 0.001, 1.0)
			if t <= 0.0:
				_lay(e)
				e.state.n -= 1
				e.state.t = lays_every
				if e.state.n <= 0:
					rest(e)
		&"poise":  # wings up, still
			e.state.beat = 0.0
			e.state.flap = lerpf(e.state.flap, PI * 0.5, minf(1.0, delta * 8.0))
			e.tell = clampf(1.0 - t / swoop_tell, 0.001, 1.0)
			if e.tell < 0.75:
				e.state.dir = (p - e.position).normalized()
			shift(e, -(e.state.dir as Vector2) * 90.0 * delta)
			if t <= 0.0:
				e.tell = 0.0
				e.state.dust = 0.0
				go(e, &"swoop", swoop_time)
				Sfx.play(&"beast_ram", e.position)
		&"swoop":
			e.state.beat = 0.0
			e.state.flap = -0.5
			var dir: Vector2 = e.state.dir
			var before: Vector2 = e.position
			shift(e, dir * swoop_speed * delta)
			e.vel = dir * 260.0
			e.state.dust -= delta
			if e.state.dust <= 0.0:
				e.state.dust = dust_every
				for s: float in [-1.0, 1.0]:
					e.shoot(dust_shot, dir.orthogonal() * s * randf_range(20.0, 75.0), dir.orthogonal() * s * e.def.radius * randf_range(0.3, 2.0) - dir * e.def.radius)
			if t <= 0.0 or e.position.distance_to(before) < swoop_speed * delta * 0.3:
				if e.state.again:
					e.state.again = false
					_aim_swoop(e, combat)
				else:
					rest(e)
		&"breathe":
			glide(e, p + Vector2(signf(e.position.x - p.x) * keep * 1.35, -40.0), delta, 1.3)
			e.state.beat = 3.0
			e.tell = clampf(1.0 - t / gale_tell, 0.001, 1.0)
			if t <= 0.0:
				e.tell = 0.0
				e.state.dir = Vector2(signf(p.x - e.position.x), 0.0) if absf(p.x - e.position.x) > 1.0 else Vector2.RIGHT
				e.state.dust = 0.0
				go(e, &"gale", gale_time)
				Sfx.play(&"release", e.position)
		&"gale":
			e.state.beat = 26.0
			glide(e, Vector2(e.position.x, p.y), delta, 0.5)
			var dir: Vector2 = e.state.dir
			if (p - e.position).dot(dir) > 0.0 and not combat.player.dead:
				combat.player.move_and_collide(dir * gale_push * delta)
			e.state.dust -= delta
			while e.state.dust <= 0.0:
				e.state.dust += gale_every * (rage if angry(e) else 1.0)
				e.shoot(scale_shot, dir.rotated(randf_range(-0.06, 0.06)) * gale_speed * randf_range(0.8, 1.15), Vector2(0, randf_range(-420.0, 420.0)))
			if t <= 0.0:
				rest(e)


func _lay(e: Enemy) -> void:
	var out: Array = (e.state.get("larvae", []) as Array).filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Enemy).alive())
	if larva != null and out.size() < brood_most:
		var at: Vector2 = e.position + Vector2(0, e.def.radius * 1.3)
		var o: Enemy = spawn(e, larva, at, Vector2(randf_range(-260.0, 260.0), 220.0))
		out.append(o)
		Combat.current.fx.ink(at, Vector2.DOWN, larva.color, 6, 1.0)
		Sfx.play(&"enemy_shot", at)
	e.state.larvae = out


## A fan of scales toward you, but for a gap that moves over from one to the next.
func _curtain(e: Enemy, player: Vector2) -> void:
	var a: float = (player - e.position).angle()
	e.state.way = clampf(float(e.state.way) + (0.16 if randf() < 0.5 else -0.16), 0.2, 0.8)
	var first: int = roundi(float(e.state.way) * (curtain - gap))
	for i: int in curtain:
		if i >= first and i < first + gap:
			continue
		var dir: Vector2 = Vector2.from_angle(a + (float(i) / maxf(1.0, curtain - 1) - 0.5) * curtain_arc)
		e.shoot(scale_shot, dir * curtain_speed, dir * e.def.radius * 0.8)


func always(e: Enemy, _combat: Combat, delta: float) -> void:
	e.state.flap = float(e.state.flap) + float(e.state.get("beat", 5.5)) * delta
	e.state.open = lerpf(e.state.open, 1.0 if e.tell > 0.0 or e.state.mode == &"gale" else 0.25, minf(1.0, delta * 8.0))
	_wings(e)


## How wide her wings are now (1: flat out).
static func width(e: Enemy) -> float:
	return 0.78 + 0.22 * sin(float(e.state.flap))


## Her wings, as parts: two fore, two hind.
func _wings(e: Enemy) -> void:
	var r: float = e.def.radius
	var w: float = width(e)
	e.parts = [e.position + Vector2(-r * 1.75 * w, -r * 0.65), e.position + Vector2(r * 1.75 * w, -r * 0.65),
		e.position + Vector2(-r * 1.2 * w, r * 0.85), e.position + Vector2(r * 1.2 * w, r * 0.85)]


func died(e: Enemy, combat: Combat) -> void:
	for p: Vector2 in e.parts:
		combat.fx.sparks(p, e.def.color, 14, 1.6)
	for o: Variant in e.state.get("larvae", []):  # they go with her
		if is_instance_valid(o) and (o as Enemy).alive():
			(o as Enemy).state.spent = true
			(o as Enemy).die()


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("flap"):
		return true
	var r: float = e.def.radius
	var w: float = width(e)
	var lift: float = cos(float(e.state.flap)) * 0.12
	var dark: Color = col.darkened(0.4)
	var pale: Color = Color("#f6d9a8") if e.flash <= 0.0 else Color.WHITE
	if e.state.mode == &"poise":
		FoeKit.aim_line(e, Vector2.ZERO, (e.state.dir as Vector2) * swoop_speed * swoop_time, e.tell, e.def.color)
	for s: float in [-1.0, 1.0]:
		var side: Vector2 = Vector2(s * r * w, r)  # (wing points are in radii)
		var hind: PackedVector2Array = []
		for p: Vector2 in [Vector2(0.15, 0.1), Vector2(1.5, 0.05), Vector2(2.05, 0.6), Vector2(1.75, 1.1), Vector2(1.5, 1.0), Vector2(1.3, 1.65), Vector2(1.0, 1.35), Vector2(0.8, 2.3), Vector2(0.5, 1.4)]:
			hind.append((p + Vector2(0, lift * p.x)) * side)
		FoeKit.poly(e, hind, dark, 5.0)
		var fore: PackedVector2Array = []
		for p: Vector2 in [Vector2(0.15, -0.35), Vector2(0.9, -1.25), Vector2(2.3, -1.75), Vector2(3.1, -1.6), Vector2(2.85, -1.05), Vector2(3.0, -0.6), Vector2(2.6, -0.35), Vector2(2.55, 0.1), Vector2(2.0, 0.15), Vector2(1.6, 0.45), Vector2(0.2, 0.2)]:
			fore.append((p - Vector2(0, lift * p.x)) * side)
		FoeKit.poly(e, fore, col, 5.0)
		for q: Array in [[Vector2(0.9, -1.0), Vector2(2.75, -1.5)], [Vector2(0.7, -0.55), Vector2(2.65, -1.0)], [Vector2(0.6, -0.15), Vector2(2.4, -0.3)]]:  # veins
			e.draw_line(((q[0] as Vector2) - Vector2(0, lift * q[0].x)) * side, ((q[1] as Vector2) - Vector2(0, lift * q[1].x)) * side, dark, 5.0)
		for q: Array in [[Vector2(1.75, -0.72), 0.46, -1.0], [Vector2(1.25, 0.72), 0.32, 1.0]]:  # the spots: eyes that open
			var at: Vector2 = ((q[0] as Vector2) + Vector2(0, lift * q[0].x * q[2])) * side
			var er: float = r * q[1]
			FoeKit.disc(e, at, er, pale, 5.0)
			e.draw_circle(at, er * 0.72, e.def.color.darkened(0.55))
			var open: float = e.state.open
			e.draw_circle(at, er * (0.2 + 0.36 * open), Color("#ffe36a").lerp(Color.WHITE, e.tell))
			e.draw_circle(at, er * 0.17 * (1.0 + open), FoeKit.INK)
	for s: float in [-1.0, 1.0]:  # feelers, combed
		var root: Vector2 = Vector2(s * r * 0.16, -r * 0.85)
		var tip: Vector2 = Vector2(s * r * (0.95 + 0.05 * sin(t * 5.0)), -r * 1.75)
		var mid: Vector2 = (root + tip) * 0.5 + Vector2(-s * r * 0.1, -r * 0.2)
		e.draw_polyline([root, mid, tip], FoeKit.INK, 7.0)
		for i: int in 6:
			var at: Vector2 = root.lerp(mid, i / 3.0) if i < 3 else mid.lerp(tip, (i - 3) / 3.0)
			e.draw_line(at, at + Vector2(s * r * 0.26, r * 0.05), FoeKit.INK, 4.0)
	for i: int in range(4, -1, -1):  # her body, banded
		var laying: float = 0.16 * absf(sin(e.tell * PI)) if e.state.mode == &"brood" and i > 1 else 0.0
		FoeKit.disc(e, Vector2(0, r * (0.05 + i * 0.27)), r * (0.42 - i * 0.055 + laying), pale if i % 2 == 0 else dark, 4.0)
	FoeKit.disc(e, Vector2(0, -r * 0.32), r * 0.46, pale, 5.0)  # a ruff
	FoeKit.disc(e, Vector2(0, -r * 0.68), r * 0.34, dark, 5.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.disc(e, Vector2(s * r * 0.2, -r * 0.7), r * 0.17, Color("#ffe36a").lerp(Color.WHITE, e.tell), 4.0)
	return true
