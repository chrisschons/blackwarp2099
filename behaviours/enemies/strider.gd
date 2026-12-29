@tool
class_name StriderBrain
extends EnemyBrain
## A walking tank on four long legs, each finding its own footing, one step at a time. It keeps its range,
## and by turns: a main laser (a thin line follows you, locks, then the beam, which sweeps slowly after you)
## and quick bursts from two turrets, one on its back and one under its belly. Its plates take most of any hit; the glowing leg joints
## are its weak spot: hurt them enough and it drops, stunned, and everything hurts it in full.
## A walker built on this: its own think() starts with `if stunned(e, solids, delta): return` and ends with _walk().

## Where its legs are, in radii from its middle, left to right (any number of them).
@export var leg_x: PackedFloat32Array = [-1.75, -0.85, 0.85, 1.75]
## Its legs in this many groups, left to right: one leg of each group steps at a time.
@export_range(1, 6, 1) var step_groups: int = 1
@export_range(0.05, 2, 0.01, "suffix:s") var step_time: float = 0.19
## A foot steps once it's this far from where it should be, in radii.
@export_range(0.1, 10, 0.1) var stride: float = 0.5

## Its joints: their colour, and their radius as a share of its own.
const WEAK: Color = Color("#ffb03c")
const JOINT: float = 0.36

## Body height over the ground.
@export_range(40, 500, 5, "suffix:px") var stand: float = 190.0
@export_range(0, 2000, 10, "suffix:px") var keep: float = 520.0
@export_group("Leg joints")
## The share of a hit that gets through while it's up.
@export_range(0, 1, 0.05) var armour_takes: float = 0.35
## Hits on the joints worth this share of its full health bring it down.
@export_range(0.01, 1, 0.01) var joint_health: float = 0.14
@export_range(0, 10, 0.1, "suffix:s") var stun: float = 4.0
@export_group("Laser")
@export_range(0, 30, 0.1, "suffix:s") var every: float = 5.5
@export_range(0, 5, 0.05, "suffix:s") var charge: float = 1.5
## It stops following you this long before it fires.
@export_range(0, 3, 0.05, "suffix:s") var lock: float = 0.4
@export_range(0, 5, 0.05, "suffix:s") var fire_time: float = 1.3
@export_range(1, 200, 1, "suffix:px") var width: float = 34.0
@export_range(0, 3, 0.05, "suffix:rad/s") var sweep: float = 0.22
@export_range(0, 5000, 50, "suffix:px") var reach: float = 2400.0
@export_group("Turret")
@export var shot: ProjectileDef
@export_range(0, 10, 0.1, "suffix:s") var burst_every: float = 2.2
@export_range(1, 20, 1) var burst: int = 4
@export_range(0, 1, 0.01, "suffix:s") var gap: float = 0.1
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 400.0


func moves_itself() -> bool:
	return true


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if float(e.state.get("stun", 0.0)) > 0.0 else dmg * armour_takes


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	if stunned(e, solids, delta):
		return
	var r: float = e.def.radius
	var to: Vector2 = combat.player.position - _muzzle(e)
	if not e.state.has("laser"):
		e.state.laser = every * 0.6
		e.state.guns = [burst_every, burst_every * 0.5]
		e.state.lefts = [0, 0]
		e.state.a = to.angle()
	var near: bool = to.length() < sight and not e.confused()
	var firing: float = e.state.get("firing", 0.0)
	var vx: float = 0.0
	if firing > 0.0:  # the beam
		e.state.firing = firing - delta
		e.state.a = rotate_toward(e.state.a, to.angle(), sweep * delta)
		var dir: Vector2 = Vector2.from_angle(e.state.a)
		e.state.len = FoeKit.beam_length(solids, _muzzle(e), dir, reach)
		FoeKit.hurt_line(combat, _muzzle(e), _muzzle(e) + dir * e.state.len, width * 0.5, 2.0)
		combat.add_shake(1.2)
	else:
		e.state.laser -= delta if near or e.state.laser < charge else 0.0
		if e.state.laser < charge:  # charging: it plants its feet
			e.tell = 1.0 - maxf(0.0, e.state.laser) / charge
			if e.state.laser > lock:
				e.state.a = rotate_toward(e.state.a, to.angle(), 2.6 * delta)
			e.state.len = FoeKit.beam_length(solids, _muzzle(e), Vector2.from_angle(e.state.a), reach)
			if e.state.laser <= 0.0:
				e.tell = 0.0
				e.state.laser = every
				e.state.firing = fire_time
				Sfx.play(&"release_full", e.position)
		elif near:
			if absf(to.x) > keep + 60.0:
				vx = signf(to.x) * speed
			elif absf(to.x) < keep - 120.0:
				vx = -signf(to.x) * speed * 0.8
			_turret(e, to, delta)
	_walk(e, solids, vx, r, delta)


## Down with its legs folded under it? Then it does nothing but get its breath (and this moves it).
func stunned(e: Enemy, solids: Solids, delta: float) -> bool:
	var down: bool = FoeKit.stunned(e, delta)
	e.state.down = move_toward(float(e.state.get("down", 0.0)), 1.0 if down else 0.0, delta * (5.0 if down else 1.6))
	if not down:
		return false
	e.tell = 0.0
	e.state.firing = 0.0
	if e.state.has("laser"):
		e.state.laser = maxf(e.state.laser, charge + 0.8)
	_walk(e, solids, 0.0, e.def.radius, delta)
	return true


## A leg joint was hit: that hurts it as much as its body would, and brings it nearer to falling. (A blast
## over several joints counts for one.)
func _on_joint_hit(part: EnemyPart, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	var e: Enemy = part.whole
	var tick: int = Engine.get_physics_frames()
	if tick == int(e.state.get("joint_tick", -1)) and e.state.joint_hit != part:
		return dmg
	e.state.joint_tick = tick
	e.state.joint_hit = part
	var combat: Combat = Combat.current
	if float(e.state.get("stun", 0.0)) <= 0.0:
		e.state.bent = float(e.state.get("bent", 0.0)) + dmg / maxf(0.01, e.max_hp * joint_health)
		if e.state.bent >= 1.0:
			e.state.bent = 0.0
			e.state.stun = stun
			combat.fx.sparks(part.position, WEAK, 16, 1.5)
			combat.fx.ring(part.position, e.def.radius * 1.6, WEAK)
			combat.add_shake(7.0)
			Sfx.play(&"ice_shatter", part.position)
	combat.damage_enemy(e, dmg, n, 0.0, 0.0, 0.0, true, source, true)
	return dmg


## What can be hit at each leg joint, kept on it.
func _place_joints(e: Enemy) -> void:
	var joints: Array = e.state.get("joints", [])
	if joints.is_empty():
		for i: int in leg_x.size():
			joints.append(EnemyPart.make(e, e.def.radius * JOINT, INF, _on_joint_hit))
		e.state.joints = joints
	for i: int in joints.size():
		if is_instance_valid(joints[i]):
			(joints[i] as EnemyPart).position = e.position + leg(e, i)[1]


## Its two turrets, on its back and under it, taking turns at a burst.
func _turret(e: Enemy, _to: Vector2, delta: float) -> void:
	for i: int in 2:
		e.state.guns[i] -= delta
		if e.state.guns[i] > 0.0:
			continue
		var left: int = e.state.lefts[i]
		left = burst - 1 if left == 0 else left - 1
		var from: Vector2 = gun_at(e, i)
		var dir: Vector2 = (Combat.current.player.position - e.position - from).normalized().rotated(randf_range(-0.06, 0.06))
		e.shoot(shot, dir * shot_speed, from + dir * e.def.radius * 0.9)
		e.state.lefts[i] = left
		e.state.guns[i] = gap if left > 0 else burst_every


## Where turret i is, from its middle: 0 on its back, 1 under it.
static func gun_at(e: Enemy, i: int) -> Vector2:
	return Vector2(0, e.def.radius * (-0.9 if i == 0 else 0.95))


## The body glides at its height; each foot stays put until it's too far behind, then steps over.
func _walk(e: Enemy, solids: Solids, vx: float, r: float, delta: float) -> void:
	var x: float = e.position.x + vx * delta
	if vx != 0.0 and solids.has_point_fast(Vector2(x + signf(vx) * r * 1.6, e.position.y)):
		x = e.position.x
		vx = 0.0
	var tall: float = stand * lerpf(1.0, 0.38, float(e.state.get("down", 0.0)))
	var ground: float = FoeKit.floor_y(solids, Vector2(x, e.position.y), stand + 260.0)
	if is_nan(ground):  # nothing under it: it drops
		e.vel.y = minf(e.vel.y + 1200.0 * delta, 700.0)
		e.position = Vector2(x, e.position.y + e.vel.y * delta)
	else:
		e.vel.y = 0.0
		var bob: float = sin(e.clock * 3.0) * 4.0
		e.position = Vector2(x, lerpf(e.position.y, ground - tall + bob, 1.0 - exp(-delta * 5.0)))
	FoeKit.keep_in(e, r)
	var feet: Array = e.state.get("feet", [])
	if feet.is_empty():
		for i: int in leg_x.size():
			var at: Vector2 = _footing(solids, e.position + Vector2(leg_x[i] * r, 0))
			feet.append({ "at": at, "from": at, "to": at, "t": 1.0 })
		e.state.feet = feet
	var busy: Dictionary = {}  # which groups have a leg in the air
	for i: int in feet.size():
		var f: Dictionary = feet[i]
		if f.t < 1.0:
			busy[_group(i)] = true
			f.t = minf(1.0, f.t + delta / step_time)
			f.at = (f.from as Vector2).lerp(f.to, smoothstep(0.0, 1.0, f.t)) - Vector2(0, sin(f.t * PI) * 46.0)
			if f.t >= 1.0:
				FoeKit.dirt(Combat.current, f.to, Vector2.UP, 4, 0.5)
	var worst: Dictionary = {}  # group → the leg that needs to step most
	var need: Dictionary = {}
	for i: int in feet.size():
		var g: int = _group(i)
		if busy.has(g) or feet[i].t < 1.0:
			continue
		var by: float = _overdue(e, feet[i].at, _want(e, i, vx))
		if by > 1.0 and by > float(need.get(g, 0.0)):
			worst[g] = i
			need[g] = by
	for g: int in worst:
		var f: Dictionary = feet[worst[g]]
		f.from = f.at
		f.to = _footing(solids, _want(e, worst[g], vx))
		f.t = 0.0
	_place_joints(e)


func _group(i: int) -> int:
	return i * step_groups / leg_x.size()


## Over where foot i should come down: far enough ahead that it's as far behind when its turn comes again.
func _want(e: Enemy, i: int, vx: float) -> Vector2:
	var turns: float = float(leg_x.size()) / step_groups
	return e.position + Vector2(leg_x[i] * e.def.radius + vx * step_time * turns * 0.5, 0)


## How badly a foot at `at` needs to step: over 1, it does.
func _overdue(e: Enemy, at: Vector2, want: Vector2) -> float:
	var far: float = at.distance_to(e.position) / (stand * 2.2)  # (it fell, say)
	return maxf(absf(at.x - want.x) / (e.def.radius * stride), far * 10.0 if far > 1.0 else 0.0)


func _footing(solids: Solids, from: Vector2) -> Vector2:
	var y: float = FoeKit.floor_y(solids, from, stand * 1.7)
	return Vector2(from.x, y if not is_nan(y) else from.y + stand)


func _muzzle(e: Enemy) -> Vector2:
	return e.position + Vector2(0, e.def.radius * 0.35)


## Leg i as it stands: hip, joint (out and up), foot; from its middle.
func leg(e: Enemy, i: int) -> PackedVector2Array:
	var r: float = e.def.radius
	var hip: Vector2 = Vector2(leg_x[i] * r * 0.45, r * 0.3)
	var foot: Vector2 = (e.state.feet[i].at as Vector2) - e.position
	return [hip, _knee(hip, foot, stand * 0.72, signf(leg_x[i])), foot]


func draw_legs(e: Enemy, col: Color, t: float) -> void:
	var r: float = e.def.radius
	var feet: Array = e.state.get("feet", [])
	var joints: Array = e.state.get("joints", [])
	var bent: float = e.state.get("bent", 0.0)
	var down: bool = float(e.state.get("stun", 0.0)) > 0.0
	for i: int in feet.size():
		var at: PackedVector2Array = leg(e, i)
		var hip: Vector2 = at[0]
		var knee: Vector2 = at[1]
		var foot: Vector2 = at[2]
		var c: Color = col.darkened(0.45) if i == 0 or i == feet.size() - 1 else col.darkened(0.2)
		for leg: Array in [[hip, knee, r * 0.3], [knee, foot, r * 0.2]]:
			e.draw_line(leg[0], leg[1], FoeKit.INK, leg[2] + 6.0)
			e.draw_line(leg[0], leg[1], c, leg[2])
		var hit: bool = i < joints.size() and is_instance_valid(joints[i]) and (joints[i] as Enemy).flash > 0.0
		var glow: Color = Color.WHITE if hit else (col.darkened(0.3) if down else WEAK.lerp(Color("#ff3f3f"), bent * (0.6 + 0.4 * sin(t * 18.0))))
		FoeKit.disc(e, knee, r * JOINT, glow, 4.0)
		e.draw_circle(knee, r * JOINT * 0.35, FoeKit.INK)
		if bent > 0.0 and not down:  # how near it is to falling
			e.draw_arc(knee, r * JOINT + 7.0, -PI / 2.0, -PI / 2.0 + TAU * bent, 20, FoeKit.INK, 8.0)
			e.draw_arc(knee, r * JOINT + 7.0, -PI / 2.0, -PI / 2.0 + TAU * bent, 20, Color.WHITE, 4.0)
		FoeKit.poly(e, [foot + Vector2(-r * 0.3, 0), foot + Vector2(0, -r * 0.3), foot + Vector2(r * 0.3, 0)], c, 3.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var dark: Color = col.darkened(0.45)
	draw_legs(e, col, t)
	for i: int in 2:  # the turrets
		var gun: Vector2 = gun_at(e, i)
		var aim: Vector2 = Combat.current.player.position - e.position - gun if Combat.current != null else Vector2.RIGHT
		e.draw_set_transform(gun, aim.angle())
		for s: float in [-1.0, 1.0]:
			e.draw_rect(Rect2(0, s * r * 0.14 - r * 0.08, r * 0.95, r * 0.16), FoeKit.INK)
		e.draw_set_transform(Vector2.ZERO)
		FoeKit.disc(e, gun, r * 0.36, dark, 3.0)
	FoeKit.poly(e, [Vector2(-r * 1.25, -r * 0.1), Vector2(-r * 0.8, -r * 0.65), Vector2(r * 0.8, -r * 0.65), Vector2(r * 1.25, -r * 0.1),
		Vector2(r * 0.85, r * 0.55), Vector2(-r * 0.85, r * 0.55)], col, 4.0)
	e.draw_line(Vector2(-r * 1.1, -r * 0.05), Vector2(r * 1.1, -r * 0.05), FoeKit.INK, 4.0)
	var muzzle: Vector2 = Vector2(0, r * 0.35)
	var dir: Vector2 = Vector2.from_angle(e.state.get("a", 0.0))
	var length: float = e.state.get("len", 0.0)
	if e.tell > 0.0:
		FoeKit.aim_line(e, muzzle, muzzle + dir * length, e.tell, Color("#ff3f5f"))
	FoeKit.disc(e, muzzle, r * 0.42, FoeKit.INK)
	e.draw_circle(muzzle, r * (0.18 + 0.2 * e.tell), Color("#ff3f5f").lerp(Color.WHITE, e.tell))
	if float(e.state.get("firing", 0.0)) > 0.0:
		FoeKit.beam(e, muzzle + dir * r * 0.4, muzzle + dir * length, width * minf(1.0, e.state.firing * 8.0), Color("#ff3f5f"), t)
	FoeKit.dizzy(e, r * 1.8, t)
	return true


## The joint between two bones of length l, bent to `side`.
static func _knee(a: Vector2, b: Vector2, l: float, side: float) -> Vector2:
	var half: float = minf(a.distance_to(b) * 0.5, l)
	return (a + b) * 0.5 + Vector2(side, -0.35).normalized() * sqrt(maxf(0.0, l * l - half * half))


func draw_reach() -> float:
	return reach
