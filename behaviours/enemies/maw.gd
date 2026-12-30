@tool
class_name MawBrain
extends BossBrain
## A mouth the size of a house, ring in ring of teeth, with tentacles all round it. It breathes in, and wherever
## you are on the screen it drags you toward those teeth, while its tentacles whip at whoever comes near; the
## throat is wide open then, and hurts more. If it gets you it bites and spits you out. Between, it comes at you
## lashing, one tentacle after another, and spits teeth. The tentacles can be shot off, one by one.

@export var tooth: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 430.0
@export_group("Vacuum")
@export_range(0, 5, 0.05, "suffix:s") var draws_breath: float = 1.1
@export_range(0, 20, 0.1, "suffix:s") var breath: float = 4.6
## Drags you this fast from anywhere (you fly at 380).
@export_range(0, 2000, 5, "suffix:px/s") var pull: float = 265.0
@export_range(0, 2000, 5, "suffix:px/s") var pull_angry: float = 310.0
## Hits do this much more while it breathes in.
@export_range(1, 10, 0.1) var open_takes: float = 1.5
@export_range(0, 20, 0.5) var bite: float = 2.0
## A whip this often as it breathes in, at someone within reach.
@export_range(0.05, 10, 0.05, "suffix:s") var whips_every: float = 1.15
@export_group("Tentacles")
@export_range(0, 12, 1) var tentacles: int = 5
## Each one's health, as a share of its own.
@export_range(0.001, 1, 0.005) var tentacle_health: float = 0.075
@export_range(10, 2000, 10, "suffix:px") var long: float = 440.0
@export_range(0, 5, 0.05, "suffix:s") var whip_tell: float = 0.5
## The arc each side of where it aims, how long the swing takes, and how far its tip is behind its root.
@export_range(0, 3, 0.05, "suffix:rad") var whip_arc: float = 1.05
@export_range(0.05, 3, 0.01, "suffix:s") var whip_time: float = 0.46
@export_range(0, 3, 0.01, "suffix:s") var whip_lag: float = 0.24
@export_range(1, 20, 1) var lashes: int = 5
@export_range(0.05, 5, 0.05, "suffix:s") var lash_every: float = 0.55
@export_group("Teeth")
@export_range(1, 20, 1) var spits: int = 3
@export_range(0.05, 5, 0.05, "suffix:s") var spit_every: float = 0.6
@export_range(1, 60, 1) var teeth: int = 11
@export_range(0, 2000, 10, "suffix:px/s") var tooth_speed: float = 420.0

const FLESH: Color = Color("#5a1230")
const LINKS: int = 13


func attacks() -> Array[StringName]:
	return [&"vacuum", &"lash", &"spit", &"lash"]


func draw_reach() -> float:
	return 1700.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg * open_takes if e.state.get("mode", &"") == &"vacuum" else dmg


func start(e: Enemy, combat: Combat) -> void:
	e.state.open = 0.3
	e.state.face = (combat.player.position - e.position).angle()
	var arms: Array = []
	for i: int in tentacles:
		var a: float = TAU * i / tentacles
		arms.append({ "arm": FoeArm.new(e.position, Vector2.from_angle(a), long, LINKS, 23.0, 7.0), "mode": &"sway", "t": 0.0, "way": 1.0, "at": 0.0, "curl": 0.7,
			"piece": EnemyPart.make(e, 9.0, e.max_hp * tentacle_health, feel, _torn_off) })
	e.state.arms = arms


func _torn_off(part: EnemyPart) -> void:
	burst_piece(part)
	for p: Vector2 in part.parts:
		Combat.current.fx.ink(p, Vector2.UP, part.def.color, 4, 1.0)


## The tentacles it still has.
static func arms_left(e: Enemy) -> Array:
	return (e.state.get("arms", []) as Array).filter(func(a: Dictionary) -> bool: return piece_whole(a.piece))


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	if attack == &"lash" and arms_left(e).is_empty():
		attack = &"spit"
	match attack:
		&"vacuum":
			go(e, &"draw_breath", draws_breath)
			Sfx.play(&"charge", e.position)
		&"lash":
			e.state.n = lashes + (3 if angry(e) else 0)
			go(e, &"lash", 0.5)
		&"spit":
			e.state.n = spits + (1 if angry(e) else 0)
			go(e, &"spit", spit_every)


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var off: Vector2 = (e.position - combat.player.position).normalized()
	glide(e, combat.player.position + off.rotated(0.25 * sin(e.clock * 0.6)) * keep, delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var p: Vector2 = combat.player.position
	var to: Vector2 = p - e.position
	var t: float = e.state.t
	match mode:
		&"draw_breath":
			e.tell = clampf(1.0 - t / draws_breath, 0.001, 1.0)
			glide(e, e.position, delta)
			if t <= 0.0:
				e.tell = 0.0
				e.state.next = whips_every * 0.6
				go(e, &"vacuum", breath)
				Sfx.play(&"enrage", e.position)
		&"vacuum":
			glide(e, e.position, delta)
			combat.add_shake(0.8)
			FoeKit.suck(combat, e.position, pull_angry if angry(e) else pull, INF, clampf((breath - t) / 0.5, 0.0, 1.0), delta)
			e.state.next -= delta
			if e.state.next <= 0.0 and to.length() < long + e.def.radius * 0.7:
				if _whip(e, to):
					e.state.next = whips_every * (rage if angry(e) else 1.0)
			if to.length() < e.def.radius * 0.75 + combat.player.radius():
				_bite(e, combat, to)
			elif t <= 0.0:
				rest(e)
		&"shut":  # it had you: teeth together
			e.state.open = 0.0
			glide(e, e.position, delta)
			if t <= 0.0:
				rest(e)
		&"lash":
			glide(e, p - to.normalized() * long * 0.72, delta, 0.8)
			if t <= 0.0:
				if e.state.n <= 0 or arms_left(e).is_empty():
					rest(e)
				elif to.length() > long * 1.5:  # (too far: it comes on)
					e.state.t = 0.1
					e.state.late = float(e.state.get("late", 0.0)) + 0.1
					if e.state.late > 2.5:
						e.state.late = 0.0
						rest(e)
				elif _whip(e, to):
					e.state.late = 0.0
					e.state.n -= 1
					e.state.t = lash_every * (rage if angry(e) else 1.0) if e.state.n > 0 else whip_tell + whip_time + whip_lag
		&"spit":
			e.tell = clampf(1.0 - t / spit_every, 0.001, 1.0)
			glide(e, p - to.normalized() * keep, delta, 0.4)
			if t <= 0.0:
				var dir: Vector2 = to.normalized()
				var odd: bool = int(e.state.n) % 2 == 1
				FoeKit.fan(e, tooth, teeth + (0 if odd else 1), 2.3, tooth_speed, dir, dir * e.def.radius * 0.6)
				e.state.open = 1.0
				e.vel = -dir * 160.0
				combat.add_shake(4.0)
				e.state.n -= 1
				e.state.t = spit_every
				if e.state.n <= 0:
					rest(e)


## The first tentacle that's free, of those nearest your side, draws back to whip at you.
func _whip(e: Enemy, to: Vector2) -> bool:
	var best: Dictionary = {}
	var least: float = INF
	for i: int in tentacles:
		var a: Dictionary = e.state.arms[i]
		var off: float = absf(angle_difference(_root_angle(e, i), to.angle()))
		if a.mode == &"sway" and off < least and piece_whole(a.piece):
			least = off
			best = a
	if best.is_empty():
		return false
	best.mode = &"back"
	best.t = whip_tell
	var arm: FoeArm = best.arm
	best.at = arm.near(to.angle())
	best.way = 1.0 if arm.angle < best.at else -1.0  # it winds back the shorter way
	Sfx.play(&"enemy_tell", e.position)
	return true


func _bite(e: Enemy, combat: Combat, to: Vector2) -> void:
	var away: Vector2 = to.normalized() if to.length() > 1.0 else Vector2.LEFT
	combat.hurt_player(away, bite)
	for i: int in 9:  # spat out, clear of its teeth
		combat.player.move_and_collide(away * 30.0)
	combat.fx.ring(e.position, e.def.radius * 1.3, FoeKit.CREAM)
	combat.add_shake(12.0)
	Sfx.play(&"beast_shockwave", e.position)
	go(e, &"shut", 0.7)


func _root_angle(e: Enemy, i: int) -> float:
	return e.clock * 0.18 + TAU * i / maxf(1.0, tentacles)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	var mode: StringName = e.state.mode
	var to: Vector2 = combat.player.position - e.position
	e.state.face = lerp_angle(e.state.face, to.angle(), 1.0 - exp(-3.0 * delta))
	var want: float = { &"vacuum": 1.0, &"draw_breath": 0.3 + 0.6 * e.tell, &"spit": 0.35 + 0.5 * e.tell }.get(mode, 0.32 + 0.05 * sin(e.clock * 2.0))
	e.state.open = lerpf(e.state.open, want, 1.0 - exp(-(6.0 if mode != &"shut" else 0.0) * delta))
	for i: int in tentacles:
		var a: Dictionary = e.state.arms[i]
		if not piece_whole(a.piece):
			continue
		var arm: FoeArm = a.arm
		var out: float = _root_angle(e, i)
		a.t -= delta
		match a.mode:
			&"sway":
				var goal: float = arm.near(out) + 0.55 * sin(e.clock * 1.5 + i * 1.9)
				if mode == &"vacuum":  # reaching for you as you come
					goal = arm.near(out + 0.6 * angle_difference(out, to.angle())) + 0.3 * sin(e.clock * 4.0 + i)
				arm.ease_to(goal, 3.0, delta)
			&"back":
				if a.t > whip_tell * 0.4:
					a.at += angle_difference(a.at, to.angle())
				arm.ease_to(float(a.at) - a.way * whip_arc * 1.3, 10.0, delta)
				if a.t <= 0.0:
					a.mode = &"whip"
					a.at = arm.angle + a.way * whip_arc * 1.3  # (from just where it has got to)
					Sfx.play(&"release", e.position)
					a.t = whip_time * 2.0
			&"whip":  # across, and back
				arm.turn_now(FoeArm.swing(whip_time * 2.0 - maxf(0.0, a.t), a.at, whip_arc * 1.3, a.way, whip_time), delta)
				if a.t <= 0.0:
					a.mode = &"sway"
		a.curl = move_toward(a.curl, 0.7 if a.mode == &"sway" else 0.1, delta * 2.0)
		arm.flow(e.position + Vector2.from_angle(out) * e.def.radius * 0.8, whip_lag, a.curl, e.clock + i, delta)
		var piece: EnemyPart = a.piece
		var parts: PackedVector2Array = []
		var radii: PackedFloat32Array = []
		arm.add_parts(parts, radii, 2)
		piece.position = parts[0]
		piece.parts = parts
		piece.part_radius = radii
		piece_touch(e, combat, piece)


func died(e: Enemy, combat: Combat) -> void:
	for a: Dictionary in arms_left(e):
		for p: Vector2 in (a.arm as FoeArm).pts:
			combat.fx.sparks(p, e.def.color, 2, 1.2)
	combat.fx.ring(e.position, e.def.radius * 2.0, e.def.color)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	if not e.state.has("arms"):
		return true
	var r: float = e.def.radius
	var mode: StringName = e.state.mode
	var open: float = e.state.open
	if mode == &"vacuum" or mode == &"draw_breath":
		_draw_wind(e, 1.0 if mode == &"vacuum" else e.tell * 0.35, t)
	for i: int in tentacles:
		var a: Dictionary = e.state.arms[i]
		var arm: FoeArm = a.arm
		if not piece_whole(a.piece):  # a stump
			var d: Vector2 = Vector2.from_angle(_root_angle(e, i))
			FoeKit.limb(e, [d * r * 0.8, d * r * (1.32 + 0.04 * sin(t * 4.0 + i))], arm.r0, arm.r0 * 0.8, col.darkened(0.25))
			FoeKit.disc(e, d * r * 1.34, arm.r0 * 0.7, FLESH, 4.0)
			continue
		var hot: Color = FoeKit.blink(col, 1.0 - a.t / whip_tell) if a.mode == &"back" else col
		if (a.piece as Enemy).flash > 0.0:
			hot = Color.WHITE
		FoeArm.draw(e, arm.shape(e), arm.r0, arm.r1, hot.darkened(0.12), a.way)
	var shake: Vector2 = Vector2(sin(t * 71.0), cos(t * 63.0)) * r * (0.02 if mode == &"vacuum" else 0.04 * e.tell)
	e.draw_set_transform(shake, 0.0)
	var rim: PackedVector2Array = []  # lumpy flesh
	for i: int in 36:
		var a: float = TAU * i / 36.0
		rim.append(Vector2.from_angle(a) * r * (1.06 + 0.05 * sin(a * 7.0 + t * 1.5) + 0.03 * sin(a * 4.0 - t * 2.3)))
	FoeKit.poly(e, rim, col, 6.0)
	for i: int in 11:  # eyes all round it, looking at you
		var a: float = TAU * i / 11.0 + 0.2
		FoeKit.eye(e, Vector2.from_angle(a) * r * 0.92, r * (0.075 + 0.025 * (i % 3)), Vector2.from_angle(float(e.state.face)))
	var hole: float = r * lerpf(0.42, 0.82, open)
	FoeKit.disc(e, Vector2.ZERO, hole, FLESH, 6.0)
	var rings: Array = [[1.0, 18, 0.5, 0.34], [0.74, 14, -0.8, 0.3], [0.5, 10, 1.2, 0.26]]
	for ring: Array in rings:  # teeth, ring in ring, turning against each other
		var at: float = hole * ring[0]
		e.draw_circle(Vector2.ZERO, at, FLESH.darkened(0.25 + 0.55 * (1.0 - ring[0])))
		var turned: float = t * ring[2] * (0.4 + 1.6 * open if mode == &"vacuum" else 0.4)
		for i: int in ring[1]:
			var a: float = turned + TAU * i / ring[1]
			var half: float = PI / ring[1] * 0.82
			FoeKit.poly(e, [Vector2.from_angle(a - half) * at, Vector2.from_angle(a) * at * (1.0 - ring[3] * lerpf(1.7, 1.0, open)), Vector2.from_angle(a + half) * at], FoeKit.CREAM if e.flash <= 0.0 else Color.WHITE, 3.0)
	e.draw_circle(Vector2.ZERO, hole * 0.34, Color.BLACK)
	if mode == &"vacuum":
		for i: int in 3:  # rings of air going down it
			var u: float = fposmod(-t * 1.8 + i / 3.0, 1.0)
			e.draw_arc(Vector2.ZERO, hole * lerpf(0.2, 1.0, u), 0.0, TAU, 30, Color(FoeKit.CREAM, 0.45 * u), 4.0)
	e.draw_set_transform(Vector2.ZERO)
	return true


## The air it draws in, from beyond the edges of the screen.
func _draw_wind(e: Enemy, k: float, t: float) -> void:
	for i: int in 64:
		var u: float = fposmod(i * 0.618 + t * (0.75 + 0.35 * fmod(i * 0.37, 1.0)), 1.0)
		var a: float = i * 2.39996 + u * 0.5
		var from: float = lerpf(1250.0, e.def.radius, u * u * 0.4 + u * 0.6)
		var d: Vector2 = Vector2.from_angle(a)
		var tail: Vector2 = Vector2.from_angle(a - 0.05) * (from + 60.0 + 120.0 * u)
		var fade: float = minf(1.0, sin(u * PI) * 1.6) * k
		e.draw_line(d * from, tail, Color(FoeKit.INK, 0.5 * fade), 7.0)
		e.draw_line(d * from, tail, Color(FoeKit.CREAM, 0.9 * fade), 3.0)
