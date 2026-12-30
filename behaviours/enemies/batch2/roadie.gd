@tool
class_name RoadieBrain
extends CycleBrain
## The Loud. Carries the amp in front of it, and plugs it into the others: whoever is on the end of its cable is shielded and plays
## faster. It swings the amp at you if you come close. Take it down first.

@export_range(0, 2000, 10, "suffix:px") var cable: float = 520.0
@export_range(1, 5, 0.05) var quicker: float = 1.8
@export_range(0, 3.1, 0.05, "suffix:rad") var arc: float = 1.0
@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.8


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun, Vector2.from_angle(float(e.state.get("face", 0.0))), arc)


func draw_reach() -> float:
	return cable


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < 210.0


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	SonicWave.sing(e, e.position, to.angle(), 0.9, 480.0, 260.0, e.def.color, { "r": e.def.radius, "push": 700.0, "thick": 9.0 })
	Sfx.play(&"beast_shockwave", e.position)
	return 0.0


func always(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	e.state.face = rotate_toward(float(e.state.get("face", to.angle())), to.angle(), 2.2 * delta)
	var who: Enemy = e.state.get("who") as Enemy if is_instance_valid(e.state.get("who")) else null
	if who != null and (not who.alive() or who.position.distance_to(e.position) > cable):
		who = null
	if who == null and not e.confused():
		var best: float = cable * 0.9
		for o: Enemy in combat.enemies:
			if o != e and o.alive() and o.is_foe() and not o.def.brain is RoadieBrain and o.position.distance_to(e.position) < best:
				best = o.position.distance_to(e.position)
				who = o
	e.state.who = who
	if who != null and FoeKit.stunned(e, 0.0) == false:
		who.ward = 0.2
		who.fire -= delta * (quicker - 1.0)


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	var who: Enemy = e.state.get("who") as Enemy if is_instance_valid(e.state.get("who")) else null
	if who == null:
		super.cruise(e, combat, to, delta)
		return
	var want: Vector2 = who.position - to.normalized() * 110.0 - e.position  # (behind who it's plugged into)
	e.vel += want.limit_length(200.0) * 5.0 * delta
	Motions.cap(e, speed, 1.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("face", 0.0)
	var d: Vector2 = Vector2.from_angle(a)
	var who: Enemy = e.state.get("who") as Enemy if is_instance_valid(e.state.get("who")) else null
	if who != null:
		var end: Vector2 = who.position - e.position
		var line: PackedVector2Array = []
		for i: int in 17:
			var u: float = i / 16.0
			line.append(end * u + Vector2(0, sin(u * PI) * 60.0) + end.orthogonal().normalized() * sin(u * 26.0 - t * 18.0) * 6.0 * sin(u * PI))
		e.draw_polyline(line, FoeKit.INK, 9.0)
		e.draw_polyline(line, FoeArt.HOT, 4.0)
		FoeKit.disc(e, line[int(fmod(t * 1.5, 1.0) * 16.0)], 7.0, Color.WHITE)
	FoeArt.trooper(e, Vector2.ZERO, r, FoeArt.side_of(d), col, FoeKit.CREAM, t)
	if not e.state.get("broken", false):
		var beat: float = clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)
		e.draw_set_transform(d * r * 1.25, a)
		FoeArt.box(e, Vector2.ZERO, Vector2(0.5, 1.25) * r, FoeArt.AMP.lerp(Color.WHITE, beat), 0.0, 5.0)
		FoeArt.box(e, Vector2(r * 0.42, 0), Vector2(0.14, 1.0) * r, FoeKit.blink(col, e.tell), 0.0, 3.0)
		for i: int in 4:
			e.draw_circle(Vector2(-r * 0.2, (i - 1.5) * r * 0.4), r * 0.1, FoeArt.HOT)
		e.draw_set_transform(Vector2.ZERO)
	FoeKit.dizzy(e, r * 1.5, t)
	return true
