@tool
class_name DandelionBrain
extends CycleBrain
## The Overgrowth. A clock of seeds on the wind. It lets them go in a slow ring that hangs, then drifts at you; bald, it's harmless until
## it has grown new ones.

@export_range(1, 40, 1) var seeds: int = 12


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	var off: float = randf() * TAU
	for i: int in seeds:
		FoeHazard.leave(e, FoeHazard.Kind.THORNS, e.position + Vector2.from_angle(off + TAU * i / seeds) * 34.0, 15.0, 4.2, FoeKit.CREAM,
			{ "vel": Vector2.from_angle(off + TAU * i / seeds) * 330.0, "drag": 1.35, "arm": 0.3 })
	e.state.bald = every
	Sfx.play(&"release", e.position)
	return 0.0


func always(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	e.state.bald = maxf(0.0, float(e.state.get("bald", 0.0)) - delta)
	e.vel += Vector2(cos(e.clock * 0.9) * 60.0, sin(e.clock * 1.4) * 40.0) * delta


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var full: float = 1.0 - float(e.state.get("bald", 0.0)) / maxf(every, 0.1)
	FoeArt.stem(e, Vector2(sin(t * 1.3) * 16.0, r * 3.1), Vector2.ZERO, 14.0, 4.0, 6.0)
	FoeArt.leaf(e, Vector2(sin(t * 1.3) * 16.0, r * 3.1), 0.7, r * 1.3, r * 0.6, FoeArt.LEAF)
	FoeArt.leaf(e, Vector2(sin(t * 1.3) * 16.0, r * 3.1), PI - 0.7, r * 1.3, r * 0.6, FoeArt.LEAF)
	for i: int in 18:
		var d: Vector2 = Vector2.from_angle(TAU * i / 18.0 + 0.05 * sin(t * 2.0))
		var far: float = r * (0.5 + 0.95 * full + 0.3 * e.tell)
		if full > 0.15:
			e.draw_line(d * r * 0.4, d * far, FoeKit.INK, 4.0)
			e.draw_line(d * r * 0.4, d * far, FoeKit.CREAM, 1.5)
			FoeKit.disc(e, d * far, 5.0 * full + 1.0, FoeKit.blink(FoeKit.CREAM, e.tell), 2.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.55, col, 4.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * r * 0.2, 0), r * 0.17, Combat.current.player.position - e.position)
	return true
