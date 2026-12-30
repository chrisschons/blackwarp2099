@tool
class_name GulperBrain
extends EnemyBrain
## All mouth. It breathes in, dragging you toward its teeth and swallowing the shots you fire into it,
## then spits out a spread: the more it swallowed, the bigger. Drawn near enough, you get its tongue: it shoots
## out, and if it gets you it reels you in and chews on you till you mash your way out (PlayerGrip). Shoot it from
## the side, or punch it while its mouth is open and it chokes.

@export var shot: ProjectileDef
@export_range(0, 1000, 10, "suffix:px") var keep: float = 340.0
@export_group("Breathing in")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.2
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.6
@export_range(0, 10, 0.1, "suffix:s") var breath: float = 1.9
@export_range(0, 2000, 10, "suffix:px") var reach: float = 620.0
## Half the cone's width.
@export_range(0, 1.5, 0.05, "suffix:rad") var arc: float = 0.5
## Drags you this fast right at its mouth, half that at the far end.
@export_range(0, 2000, 10, "suffix:px/s") var pull: float = 290.0
@export_range(0, 5, 0.05, "suffix:rad/s") var turn: float = 0.9
## Choking after a Beast attack in the mouth.
@export_range(0, 10, 0.1, "suffix:s") var choke: float = 2.0
@export_group("Tongue")
## Out it comes once you're this near (while it breathes in).
@export_range(0, 1000, 10, "suffix:px") var lick_from: float = 330.0
@export_range(0, 3, 0.05, "suffix:s") var lick_tell: float = 0.35
@export_range(10, 1000, 10, "suffix:px") var tongue: float = 430.0
## Shoots out this fast, and is back in after this long.
@export_range(10, 5000, 10, "suffix:px/s") var tongue_speed: float = 1500.0
@export_range(0.05, 3, 0.05, "suffix:s") var pulls_back: float = 0.35
## With you on it, it reels in this fast.
@export_range(10, 5000, 10, "suffix:px/s") var reels: float = 620.0
## Presses to get out, or this long; it chews this often meanwhile.
@export_range(1, 60, 1) var presses: int = 9
@export_range(0, 20, 0.1, "suffix:s") var holds: float = 4.5
@export_range(0.05, 10, 0.05, "suffix:s") var chews_every: float = 1.1
@export_group("Spitting")
@export_range(0, 5, 0.05, "suffix:s") var chew: float = 0.5
@export_range(1, 40, 1) var shots: int = 5
## Up to this many more, one for each shot it swallowed.
@export_range(0, 40, 1) var more: int = 8
@export_range(0, 6, 0.05, "suffix:rad") var spread: float = 1.0
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 400.0

const TONGUE: Color = Color("#ff6f8d")


func draw_reach() -> float:
	return reach


## Is a hit going along n into the mouth of one facing `face`?
static func in_mouth(face: float, n: Vector2) -> bool:
	return n != Vector2.ZERO and (-n).dot(Vector2.from_angle(face)) > 0.6


## How fast it drags something `to` away from it (from the mouth).
static func drag_at(to: Vector2, face: float, half: float, far: float, fast: float) -> float:
	var d: float = to.length()
	if d > far or d < 1.0 or absf(angle_difference(face, to.angle())) > half:
		return 0.0
	return fast * lerpf(1.0, 0.5, d / far)


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, status: bool) -> float:
	if status or (float(e.state.get("in", 0.0)) <= 0.0 and not e.state.has("lick")) or not in_mouth(e.state.get("face", 0.0), n):
		return dmg
	if source != null and source.breaks_shields:
		e.state["in"] = 0.0
		if e.state.has("lick"):
			_end_lick(e)
			e.state.chew = 0.0
		e.state.stun = choke
		e.state.fed = 0
		Combat.current.fx.sparks(e.position + Vector2.from_angle(e.state.face) * e.def.radius, FoeKit.CREAM, 12, 1.3)
		Combat.current.add_shake(5.0)
		return dmg
	e.state.fed = mini(int(e.state.get("fed", 0)) + 1, more)
	return 0.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("face"):
		e.state.face = to.angle()
	var inhaling: float = e.state.get("in", 0.0)
	var wide: float = 1.0 if inhaling > 0.0 or e.state.has("lick") or float(e.state.get("stun", 0.0)) > 0.0 else 0.75 * e.tell
	e.state.open = move_toward(float(e.state.get("open", 0.0)), wide, delta * 5.0)
	if e.confused() and e.state.has("lick"):
		_end_lick(e)
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.fire = wind_up + 0.5
		return
	if e.state.has("lick"):
		_lick(e, combat, delta)
		return
	if inhaling > 0.0:
		e.state["in"] = inhaling - delta
		e.state.face = rotate_toward(e.state.face, to.angle(), turn * delta)
		Motions.brake(e, 4.0, delta)
		_drag(e, combat, delta)
		if to.length() < lick_from and absf(angle_difference(e.state.face, to.angle())) < 1.0:
			e.state["in"] = 0.0
			e.state.lick = 0.0
			Sfx.play(&"enemy_tell", e.position)
		elif e.state["in"] <= 0.0:
			e.state.chew = chew
		return
	if float(e.state.get("chew", 0.0)) > 0.0:
		e.state.chew -= delta
		e.state.face = rotate_toward(e.state.face, to.angle(), turn * 2.0 * delta)
		Motions.brake(e, 4.0, delta)
		if e.state.chew <= 0.0:
			_spit(e, combat)
		return
	if (to.length() > sight or e.confused()) and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up)
		return
	e.fire -= delta
	e.state.face = rotate_toward(e.state.face, to.angle(), 3.0 * delta)
	if e.fire < wind_up and (e.tell > 0.0 or to.length() < reach * 0.9):
		if e.tell <= 0.0:
			e.fire = wind_up
		e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		Motions.brake(e, 5.0, delta)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.state["in"] = breath
			e.state.fed = 0
			Sfx.play(&"charge", e.position)
		return
	e.fire = maxf(e.fire, wind_up * 0.5)
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.6, delta)
	e.vel += Vector2(0, cos(e.clock * 1.8)) * 70.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _drag(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	var to: Vector2 = p.position - e.position
	var v: float = drag_at(to, e.state.face, arc, reach, pull)
	if v <= 0.0 or to.length() < e.def.radius + p.radius() or p.fixed or p.dead or p.dashing():
		return
	if FoeKit.beam_length(FoeKit.solids_of(e), e.position, to.normalized(), to.length()) < to.length() - 24.0:
		return  # behind terrain
	p.move_and_collide(-to.normalized() * v * delta)  # (stops at terrain)


func _tongue_root(e: Enemy) -> Vector2:
	return e.position + Vector2.from_angle(e.state.face) * e.def.radius * 0.2


## `lick`: seconds into it. `out`: how far its tip is out. `has`: it's got you.
func _lick(e: Enemy, combat: Combat, delta: float) -> void:
	Motions.brake(e, 5.0, delta)
	var p: Player = combat.player
	var was: float = e.state.lick
	e.state.lick = was + delta
	var to: Vector2 = p.position - e.position
	if e.state.lick < lick_tell:
		e.state.face = rotate_toward(e.state.face, to.angle(), 4.0 * delta)
		e.tell = clampf(e.state.lick / lick_tell, 0.001, 1.0)
		return
	e.tell = 0.0
	if was < lick_tell:
		e.state.out = 0.0
		e.state.has = false
		e.state.back = false
		Sfx.play(&"release", e.position)
	if e.state.has:
		_hold(e, combat, delta)
		return
	var dir: Vector2 = Vector2.from_angle(e.state.face)
	var root: Vector2 = _tongue_root(e)
	if e.state.back:
		e.state.out -= tongue / pulls_back * delta
		if e.state.out <= 0.0:
			_end_lick(e)
		return
	e.state.out += tongue_speed * delta
	var far: float = FoeKit.beam_length(FoeKit.solids_of(e), root, dir, tongue)  # (it stops at terrain)
	var tip: Vector2 = root + dir * minf(e.state.out, far)
	if not p.dead and not p.fixed and Geometry2D.get_closest_point_to_segment(p.position, root, tip).distance_to(p.position) < p.radius() + 15.0:
		e.state.out = root.distance_to(p.position)
		if p.grip.grab(e, presses, holds):
			e.state.has = true
			e.state.bites = 0.0
			combat.add_shake(4.0)
			Sfx.play(&"enemy_tell", p.position)
			return
		e.state.back = true
	elif e.state.out >= far:
		e.state.out = far
		e.state.back = true


## You're on its tongue: in you go, and it chews on you till you're loose. Then you pop out, and it gags.
func _hold(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	var dir: Vector2 = Vector2.from_angle(e.state.face)
	if not p.grip.held_by(e):
		_spit_out(e, combat)
		e.state.stun = choke * 0.6
		return
	var root: Vector2 = _tongue_root(e)
	var inside: float = e.def.radius * 0.7
	e.state.out = move_toward(e.state.out, inside, reels * delta)
	p.position = root + dir * e.state.out + (Vector2(sin(e.clock * 37.0), cos(e.clock * 31.0)) * 3.0 if e.state.out <= inside else Vector2.ZERO)
	p.velocity = Vector2.ZERO
	if e.state.out <= inside:
		e.state.bites -= delta
		if e.state.bites <= 0.0:
			e.state.bites = chews_every
			combat.hurt_player(dir)


func _spit_out(e: Enemy, combat: Combat) -> void:
	var p: Player = combat.player
	var dir: Vector2 = Vector2.from_angle(e.state.face)
	for i: int in 6:
		p.move_and_collide(dir * 26.0)
	combat.fx.ring(e.position + dir * e.def.radius, 60.0, TONGUE)
	_end_lick(e)


func _end_lick(e: Enemy) -> void:
	if e.state.get("has", false) and Combat.current.player.grip.held_by(e):
		Combat.current.player.grip.let_go()
	for key: String in ["lick", "out", "has", "back"]:
		e.state.erase(key)
	e.state.chew = chew


func _spit(e: Enemy, combat: Combat) -> void:
	var dir: Vector2 = Vector2.from_angle(e.state.face)
	var fed: int = e.state.get("fed", 0)
	FoeKit.fan(e, shot, shots + fed, spread * (1.0 + 0.5 * fed / maxf(1.0, more)), shot_speed, dir, dir * e.def.radius)
	e.state.fed = 0
	e.state.open = 1.0
	e.fire = every
	e.vel = -dir * speed
	combat.add_shake(3.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var face: float = e.state.get("face", 0.0)
	var open: float = e.state.get("open", 0.0)
	var inhaling: bool = float(e.state.get("in", 0.0)) > 0.0
	var chewing: float = float(e.state.get("chew", 0.0)) / maxf(chew, 0.01)
	var full: float = float(e.state.get("fed", 0)) / maxf(1.0, more)
	e.draw_set_transform(Vector2.ZERO, face)
	if inhaling or e.tell > 0.0:  # the air it's drawing in
		var k: float = 1.0 if inhaling else e.tell * 0.5
		e.draw_colored_polygon([Vector2(r * 0.5, 0), Vector2.from_angle(-arc) * reach, Vector2.from_angle(-arc * 0.5) * reach, Vector2.RIGHT * reach, Vector2.from_angle(arc * 0.5) * reach, Vector2.from_angle(arc) * reach],
			Color(e.def.color, 0.12 * k))
		for i: int in 16 if inhaling else 0:
			var u: float = fposmod(i * 0.618 - t * 1.5, 1.0)
			var a: float = arc * 0.92 * (2.0 * fmod(i * 0.73, 1.0) - 1.0)
			var from: float = lerpf(r, reach, u)
			e.draw_line(Vector2.from_angle(a) * from, Vector2.from_angle(a) * minf(reach, from + 26.0 + 50.0 * u), Color(FoeKit.CREAM, minf(1.0, (1.0 - u) * 3.0) * 0.8), 4.0)
	var licking: bool = e.state.has("lick") and e.state.has("out")
	var jaw: float = 0.1 + open * 0.62 + (0.12 * absf(sin(t * 28.0)) if chewing > 0.0 else 0.0)
	var swell: float = 1.0 + 0.22 * full + 0.06 * sin(t * 24.0) * chewing
	for i: int in 3:  # fins at the back
		var a: float = PI + (i - 1) * 0.6
		var tip: Vector2 = Vector2.from_angle(a + 0.12 * sin(t * 6.0 + i)) * r * 1.6
		FoeKit.poly(e, [Vector2.from_angle(a - 0.24) * r * 0.9, tip, Vector2.from_angle(a + 0.24) * r * 0.9], col.darkened(0.3), 4.0)
	var back: PackedVector2Array = [Vector2(-r * 0.35, 0)]  # the body, a bite out of its front
	for i: int in 17:
		var a: float = lerpf(jaw, TAU - jaw, i / 16.0)
		back.append(Vector2.from_angle(a) * r * (swell if i > 0 and i < 16 else 1.05))
	e.draw_circle(Vector2.ZERO, r * 0.8, Color("#5a1230"))  # its throat
	if licking:
		var out: float = e.state.out
		if out > 8.0:
			var line: PackedVector2Array = []
			var slack: float = 0.0 if e.state.has else 1.0
			for i: int in 13:  # (it ripples as it flies, and is taut with you on it)
				var u: float = i / 12.0
				line.append(Vector2(r * 0.2 + out * u, sin(u * 9.0 - t * 34.0) * 9.0 * slack * sin(u * PI)))
			FoeKit.limb(e, line, 13.0, 9.0, TONGUE, 4.0)
			e.draw_polyline(line, TONGUE.darkened(0.3), 3.0)
	FoeKit.poly(e, back, FoeKit.blink(col, maxf(e.tell, 1.0 - chewing if chewing > 0.0 else 0.0)), 4.0)
	for s: float in [-1.0, 1.0]:
		var lip: Vector2 = Vector2.from_angle(s * jaw)
		var inward: Vector2 = lip.orthogonal() * s
		for i: int in 3:  # teeth
			var at: Vector2 = lip * r * (0.98 - i * 0.27)
			FoeKit.poly(e, [at, at - lip * r * 0.22, at - lip * r * 0.11 + inward * r * (0.12 + 0.16 * open)], FoeKit.CREAM, 3.0)
		FoeKit.eye(e, Vector2.from_angle(s * (jaw + 0.55)) * r * 0.72, r * 0.2, Vector2.RIGHT)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.dizzy(e, r * 1.2, t)
	return true
