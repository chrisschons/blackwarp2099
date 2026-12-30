@tool
class_name MineLayerBrain
extends CycleBrain
## The Fleet. A little quadcopter that crosses your path and leaves mines hanging in it.

@export_range(1, 12, 1) var mines: int = 3


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	var ahead: Vector2 = to + combat.player.velocity * 0.9 + Vector2(0, sin(e.clock * 1.3) * keep * 0.7) + Vector2.from_angle(e.clock * 0.8) * keep * 0.7
	e.vel += (ahead * 3.0).limit_length(speed * 4.0) * delta
	Motions.separate(e, combat.enemies, 200.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	for i: int in mines:
		FoeHazard.leave(e, FoeHazard.Kind.MINE, e.position + Vector2(0, 26), 105.0, 5.5, e.def.color, { "vel": Vector2((i - (mines - 1) * 0.5) * 230.0, 150.0), "arm": 0.8 })
	Sfx.play(&"block", e.position)
	return 0.0


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	e.draw_set_transform(Vector2.ZERO, clampf(e.vel.x * 0.001, -0.4, 0.4))
	for s: float in [-1.0, 1.0]:
		e.draw_line(Vector2.ZERO, Vector2(s * 1.5, -0.5) * r, FoeKit.INK, 9.0)
		var w: float = r * 0.95 * absf(cos(t * 31.0 + s)) + 4.0
		e.draw_line(Vector2(s * 1.5 * r - w, -0.72 * r), Vector2(s * 1.5 * r + w, -0.72 * r), FoeKit.INK, 8.0)
		e.draw_line(Vector2(s * 1.5 * r - w, -0.72 * r), Vector2(s * 1.5 * r + w, -0.72 * r), FoeArt.STEEL_LIGHT, 4.0)
		FoeKit.disc(e, Vector2(s * 1.5, -0.5) * r, r * 0.2, FoeArt.STEEL, 3.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-1, -0.3), Vector2(-0.5, -0.7), Vector2(0.5, -0.7), Vector2(1, -0.3), Vector2(0.6, 0.45), Vector2(-0.6, 0.45)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 3.0)
	FoeKit.eye(e, Vector2(0, -0.12) * r, r * 0.34, Combat.current.player.position - e.position)
	FoeKit.disc(e, Vector2(0, 0.72 + 0.3 * e.tell) * r, r * 0.34, col.darkened(0.4), 3.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
