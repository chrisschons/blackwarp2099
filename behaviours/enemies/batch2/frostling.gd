@tool
class_name FrostlingBrain
extends CycleBrain
## The Cold. An imp with an icicle for a hat. It takes the icicle off, breaks it, and throws the pieces: three, one after another, each a little ahead
## of you.

@export_range(1, 12, 1) var throws: int = 3
@export_range(0.05, 2, 0.01, "suffix:s") var gap: float = 0.18


func begin(_e: Enemy, _combat: Combat, _to: Vector2) -> float:
	return gap * throws


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 3.0, delta)
	for i: int in throws:
		if passes(e, gap * (i + 0.5), delta):
			var lead: Vector2 = to + combat.player.velocity * to.length() / shot_speed * 0.35 * i
			e.shoot(shot, lead.normalized() * shot_speed)


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	for w: float in [-1.0, 1.0]:
		FoeArt.shard(e, Vector2(-0.3 * s * r, 0), (PI if s > 0.0 else 0.0) + w * (0.35 + 0.4 * sin(t * 18.0)), r * 1.7, r * 0.6)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.6, 0.3), Vector2(-0.55, -0.5), Vector2(0.5, -0.55), Vector2(0.7, 0.2), Vector2(0.2, 1.1), Vector2(-0.2, 1.1)] if s > 0.0 else [Vector2(0.6, 0.3), Vector2(0.55, -0.5), Vector2(-0.5, -0.55), Vector2(-0.7, 0.2), Vector2(-0.2, 1.1), Vector2(0.2, 1.1)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 3.0)
	if not busy(e):
		var lift: float = e.tell * r * 0.9
		FoeArt.shard(e, Vector2(0, -r * 0.45 - lift), -PI / 2.0 + 0.25 * s * (1.0 - e.tell), r * 1.6, r * 0.75, Color.WHITE)
	FoeKit.eye(e, Vector2(0.28 * s, -0.12) * r, r * 0.34, Combat.current.player.position - e.position, FoeKit.INK)
	e.draw_line(Vector2(0.05 * s, 0.38) * r, Vector2(0.55 * s, 0.26) * r, FoeKit.INK, 3.0)
	return true
