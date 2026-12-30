@tool
class_name BassistBrain
extends CycleBrain
## The Loud. Big, slow, and never hurries. Plays low notes that swing up and down as they come: big, heavy, and easier to
## fly through than round.

@export_range(1, 12, 1) var notes: int = 4
@export_range(0.05, 2, 0.01, "suffix:s") var gap: float = 0.34


func begin(_e: Enemy, _combat: Combat, _to: Vector2) -> float:
	return gap * notes


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 3.0, delta)
	for i: int in notes:
		if passes(e, gap * (i + 0.2), delta):
			e.shoot(shot, to.normalized() * shot_speed, to.normalized() * e.def.radius * 2.0)
			e.state.strum = 1.0
			combat.add_shake(1.5)


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	e.state.strum = move_toward(float(e.state.get("strum", 0.0)), 0.0, delta * 4.0)
	FoeKit.turn_to(e, to.x, delta)
	e.aim = e.aim.slerp(to.normalized(), minf(1.0, 4.0 * delta)).normalized()


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var strum: float = e.state.get("strum", 0.0)
	FoeArt.trooper(e, Vector2(0, 2.0 * sin(t * 4.0)), r, s, Color("#4b3a5e") if e.flash <= 0.0 else Color.WHITE, Color("#7fe3ff"), t)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.95, 0), Vector2(0.95, 0), Vector2(0.5, -0.2), Vector2(0.42, -0.6), Vector2(-0.42, -0.6), Vector2(-0.5, -0.2)], Vector2(0.08 * s, -1.08) * r, 0.1 * s, r), col, 3.0)  # a hat
	FoeArt.guitar(e, Vector2(-0.1 * s, 0.35) * r, e.aim.angle() - 0.0 * s, r * 0.68, col, false, maxf(e.tell * 0.7, strum))
	FoeKit.limb(e, [Vector2(-0.3 * s, -0.25) * r, Vector2(-0.55 * s, 0.2) * r, Vector2(-0.05 * s, 0.35 + 0.2 * strum) * r], r * 0.17, r * 0.18, Color("#4b3a5e"))
	return true
