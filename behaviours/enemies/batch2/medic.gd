@tool
class_name MedicBrain
extends CycleBrain
## The Fleet. Stays behind its friends and keeps a beam on whichever is worst hurt. It has no gun: but the beam burns you if you fly through it.

@export_range(0, 1000, 5, "suffix:hp/s") var heals: float = 9.0
@export_range(0, 2000, 10, "suffix:px") var reach: float = 560.0


func draw_reach() -> float:
	return reach


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	FoeKit.turn_to(e, to.x, delta)
	if e.confused():
		e.state.who = null
		Motions.brake(e, 3.0, delta)
		return
	var who: Enemy = null
	var worst: float = 2.0
	for o: Enemy in combat.enemies:
		if o != e and o.alive() and o.is_foe() and not o.def.brain is MedicBrain and o.position.distance_to(e.position) < reach * 1.6 and o.hp / o.max_hp < worst:
			worst = o.hp / o.max_hp
			who = o
	e.state.who = who
	var away: Vector2 = -to.normalized()
	if who == null:
		Motions.keep_distance(e, to, keep * 1.6, speed, 3.0, 1.0, delta)
	else:
		e.vel += (who.position + away.rotated(0.4) * 170.0 - e.position).limit_length(220.0) * 6.0 * delta
		if who.position.distance_to(e.position) < reach:
			who.hp = minf(who.max_hp, who.hp + heals * delta)
			FoeKit.hurt_line(combat, e.position, who.position, 7.0)
	Motions.separate(e, combat.enemies, 200.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var who: Enemy = e.state.get("who") as Enemy if is_instance_valid(e.state.get("who")) else null
	if who != null and who.position.distance_to(e.position) < reach:
		var end: Vector2 = who.position - e.position
		var pts: PackedVector2Array = []
		for i: int in 19:
			var u: float = i / 18.0
			pts.append(end * u + end.orthogonal().normalized() * sin(u * 18.0 - t * 12.0) * 10.0 * sin(u * PI))
		e.draw_polyline(pts, FoeKit.INK, 12.0)
		e.draw_polyline(pts, Color("#7dff9a"), 6.0)
		for i: int in 3:
			var p: Vector2 = end * fmod(t * 0.9 + i / 3.0, 1.0)
			e.draw_line(p - Vector2(8, 0), p + Vector2(8, 0), Color.WHITE, 5.0)
			e.draw_line(p - Vector2(0, 8), p + Vector2(0, 8), Color.WHITE, 5.0)
	FoeArt.trooper(e, Vector2.ZERO, r, s, col, Color("#7dff9a"), t)
	e.draw_line(Vector2(-0.22, 0.05) * r, Vector2(0.26, 0.05) * r, Color("#ff4f5e"), r * 0.18)
	e.draw_line(Vector2(0.02, -0.2) * r, Vector2(0.02, 0.3) * r, Color("#ff4f5e"), r * 0.18)
	FoeArt.box(e, Vector2(0.7 * s, 0.1) * r, Vector2(0.4, 0.2) * r, FoeArt.STEEL_LIGHT, 0.0, 3.0)
	return true
