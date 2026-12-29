@tool
class_name ConductorBrain
extends EnemyBrain
## Doesn't fight itself: four helpers circle it and do the shooting. First they fire at you one after
## another; then they fly out, make a ring round you and all shoot inward. Each can be shot down, and
## it calls another every few seconds. Without them it only runs. They go when it dies.

@export var helper: EnemyDef
@export var shot: ProjectileDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 420.0
@export_range(1, 12, 1) var count: int = 4
## Calls a new one this often while any are missing.
@export_range(0, 60, 0.1, "suffix:s") var calls: float = 4.0
@export_range(0, 1000, 5, "suffix:px") var orbit: float = 105.0
@export_range(0, 10, 0.1, "suffix:rad/s") var spin: float = 1.7
@export_group("One after another")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.4
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.6
@export_range(0, 2, 0.01, "suffix:s") var gap: float = 0.16
@export_range(1, 10, 1) var rounds: int = 2
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 380.0
@export_group("Round you")
@export_range(0, 1000, 5, "suffix:px") var ring: float = 270.0
## Flying out to you.
@export_range(0, 5, 0.05, "suffix:s") var fly: float = 0.7
## Then aiming, before the first shot.
@export_range(0, 5, 0.05, "suffix:s") var aiming: float = 0.65
@export_range(1, 10, 1) var volleys: int = 3
@export_range(0, 2, 0.01, "suffix:s") var volley_gap: float = 0.28
enum Doing { CIRCLE, IN_TURN, ROUND_YOU }


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	e.aim = to.normalized()
	var choir: Array = _choir(e, combat, delta)
	var here: Array = choir.filter(func(o: Variant) -> bool: return o != null)
	var near: bool = to.length() < sight and not e.confused()
	var doing: Doing = e.state.get("doing", Doing.CIRCLE)
	e.state.turn = float(e.state.get("turn", 0.0)) + spin * (0.35 if doing == Doing.ROUND_YOU else 1.0) * delta
	e.state.t = float(e.state.get("t", 0.0)) + delta
	if doing != Doing.CIRCLE and here.is_empty():
		_rest(e)
	match doing:
		Doing.CIRCLE:
			e.state.mid = e.position
			e.state.ring = orbit
			if near and not here.is_empty():
				e.fire -= delta
				if e.fire <= 0.0:
					e.state.doing = Doing.ROUND_YOU if e.state.get("last", Doing.ROUND_YOU) == Doing.IN_TURN else Doing.IN_TURN
					e.state.last = e.state.doing
					e.state.t = 0.0
					e.state.fired = 0
					e.state.at = combat.player.position + combat.player.velocity * 0.25
		Doing.IN_TURN:
			e.state.mid = e.position
			_in_turn(e, combat, choir)
		Doing.ROUND_YOU:
			_round_you(e, choir)
	if here.is_empty() and near:
		e.vel -= to.normalized() * speed * 3.0 * delta
	elif near:
		Motions.keep_distance(e, to, keep, speed, 2.5, 1.0, delta)
	else:
		Motions.go_home(e, speed, 2.0, delta)
	e.vel += Vector2(0, cos(e.clock * 2.2)) * 60.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 6.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _rest(e: Enemy) -> void:
	e.state.doing = Doing.CIRCLE
	e.fire = every


## Its helpers by place in the ring (null: missing), calling one if it's time to.
func _choir(e: Enemy, combat: Combat, delta: float) -> Array:
	var choir: Array = e.state.get("choir", [])
	if choir.is_empty():  # all of them at first
		for i: int in count:
			choir.append(_call(e, i))
		e.state.call = calls
	for i: int in choir.size():
		if not is_instance_valid(choir[i]) or not (choir[i] as Enemy).alive():
			choir[i] = null
		elif (choir[i] as Enemy).is_inside_tree():  # (its state is made as it joins)
			(choir[i] as Enemy).state.host = e
			(choir[i] as Enemy).state.place = i
	var free: int = choir.find(null)
	if free < 0:
		e.state.call = calls
	else:
		e.state.call = float(e.state.get("call", calls)) - delta
		if e.state.call <= 0.0:
			e.state.call = calls
			choir[free] = _call(e, free)
			combat.fx.ring(e.position, e.def.radius * 1.8, e.def.color)
	e.state.choir = choir
	return choir


func _call(e: Enemy, i: int) -> Enemy:
	return spawn(e, helper, e.position + Vector2.from_angle(TAU * i / count) * e.def.radius, Vector2.ZERO)


## Where the helper in this place belongs now.
func place_of(e: Enemy, i: int) -> Vector2:
	return (e.state.get("mid", e.position) as Vector2) + Vector2.from_angle(float(e.state.get("turn", 0.0)) + TAU * i / count) * float(e.state.get("ring", orbit))


func _in_turn(e: Enemy, combat: Combat, choir: Array) -> void:
	var t: float = e.state.t
	for i: int in choir.size():
		var o: Enemy = choir[i]
		if o == null:
			continue
		var k: int = int(e.state.fired)  # the next to fire blinks
		o.tell = clampf(1.0 - (wind_up + gap * (posmod(i - k, count) + k) - t) / wind_up, 0.0, 1.0) if k < count * rounds else 0.0
		o.aim = (combat.player.position - o.position).normalized()
	while int(e.state.fired) < count * rounds and t >= wind_up + gap * int(e.state.fired):
		var o: Enemy = choir[int(e.state.fired) % count]
		e.state.fired += 1
		if o != null:
			o.shoot(shot, o.aim * shot_speed, o.aim * o.def.radius)
	if int(e.state.fired) >= count * rounds:
		_rest(e)


func _round_you(e: Enemy, choir: Array) -> void:
	var t: float = e.state.t
	var k: float = smoothstep(0.0, fly, t)
	var over: float = fly + aiming + volley_gap * (volleys - 1)
	e.state.mid = e.position.lerp(e.state.at, k)
	e.state.ring = lerpf(orbit, ring, k)
	var shoot: bool = int(e.state.fired) < volleys and t >= fly + aiming + volley_gap * int(e.state.fired)
	for o: Enemy in choir:
		if o == null:
			continue
		o.aim = ((e.state.at as Vector2) - o.position).normalized()
		o.tell = clampf((t - fly) / maxf(aiming, 0.01), 0.0, 1.0) if t < over else 0.0
		if shoot:
			o.shoot(shot, o.aim * shot_speed, o.aim * o.def.radius)
	if shoot:
		e.state.fired += 1
	if t >= over + 0.25:
		_rest(e)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var busy: float = 1.0 if e.state.get("doing", Doing.CIRCLE) != Doing.CIRCLE else 0.0
	e.draw_arc(Vector2.ZERO, orbit, 0.0, TAU, 40, Color(e.def.color, 0.25), 2.0)
	for s: float in [-1.0, 1.0]:  # arms, conducting
		var a: float = -0.5 + sin(t * (3.0 + 7.0 * busy) + s) * (0.25 + 0.4 * busy)
		var hand: Vector2 = Vector2(s * cos(a), sin(a)) * r * 1.45
		var elbow: Vector2 = Vector2(s * r * 1.05, r * 0.45)
		FoeKit.limb(e, [Vector2(s * r * 0.55, r * 0.1), elbow, hand], 6.0, 4.0, col.darkened(0.3))
		if s > 0.0:  # the baton
			var tip: Vector2 = hand + Vector2.from_angle(a - 0.7) * r * 0.9
			e.draw_line(hand, tip, FoeKit.INK, 9.0)
			e.draw_line(hand, tip, FoeKit.CREAM, 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.6, 0), Vector2(r * 0.6, 0), Vector2(r * 0.95, r * 1.15), Vector2(r * 0.3, r * 0.8), Vector2(0, r * 1.2), Vector2(-r * 0.3, r * 0.8), Vector2(-r * 0.95, r * 1.15)],
		col.darkened(0.15), 4.0)  # its coat
	FoeKit.disc(e, Vector2(0, -r * 0.25), r * 0.72, col, 4.0)
	FoeKit.poly(e, [Vector2(-r * 0.75, -r * 0.7), Vector2(-r * 0.5, -r * 1.35), Vector2(-r * 0.2, -r * 0.95), Vector2(0, -r * 1.5), Vector2(r * 0.2, -r * 0.95), Vector2(r * 0.5, -r * 1.35), Vector2(r * 0.75, -r * 0.7)],
		FoeKit.CREAM, 4.0)
	FoeKit.eye(e, Vector2(0, -r * 0.22), r * 0.36, e.aim, col.darkened(0.3))
	return true
