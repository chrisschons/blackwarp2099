@tool
class_name CuckooBrain
extends CycleBrain
## The Odd. A clockwork bird. It flies level, side-on, on tick-tock wings, stops dead, and darts straight along its beak. Then its spring needs winding: it hangs there, turning its key.

@export_range(0, 3000, 10, "suffix:px/s") var dart: float = 980.0


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	var want: Vector2 = to + Vector2(-FoeArt.side_of(to) * keep, sin(e.clock * 2.0 + e.home.y) * 60.0)
	e.vel += (want * 3.0).limit_length(speed * 4.0) * delta
	Motions.separate(e, combat.enemies, 80.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)
	FoeKit.turn_to(e, to.x, delta)


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.go = Vector2(FoeArt.side_of(to), clampf(to.y / maxf(absf(to.x), 1.0), -0.6, 0.6)).normalized()
	e.state.side = FoeArt.side_of(to)
	Sfx.play(&"release", e.position)
	return 1.2


func act(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	if since(e) < 0.45:
		e.vel = (e.state.go as Vector2) * dart
	else:
		Motions.brake(e, 7.0, delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var tock: float = 1.0 if fmod(t * 5.0, 1.0) < 0.5 else -1.0  # (it ticks, it doesn't flap)
	e.draw_line(Vector2(-0.8 * s, -0.1) * r, Vector2(-1.6 * s, -0.1) * r, FoeKit.INK, 5.0)
	for k: float in [-1.0, 1.0]:  # its key
		e.draw_set_transform(Vector2(-1.75 * s, -0.1 + k * 0.32 * cos(t * 7.0)) * r, 0.0, Vector2(0.6, 1.0))
		FoeKit.disc(e, Vector2.ZERO, r * 0.3, Color("#e0a83c"), 3.0)
	e.draw_set_transform(Vector2.ZERO)
	FoeArt.leaf(e, Vector2(-0.5 * s, 0.1) * r, PI / 2.0 + s * 1.1, r * 1.4, r * 0.6, col.darkened(0.3))
	FoeKit.poly(e, FoeArt.put([Vector2(-1.0 * s, -0.1), Vector2(-0.4 * s, -0.6), Vector2(0.4 * s, -0.75), Vector2(0.9 * s, -0.4), Vector2(0.75 * s, 0.35), Vector2(0.0, 0.75), Vector2(-0.7 * s, 0.45)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 3.0)
	FoeArt.leaf(e, Vector2(-0.1 * s, -0.1) * r, -PI / 2.0 - s * (0.5 + 0.7 * tock), r * 1.6, r * 0.75, col.lightened(0.15))
	FoeKit.poly(e, FoeArt.put([Vector2(0.8 * s, -0.45), Vector2(1.7 * s, -0.2), Vector2(0.8 * s, 0.05)], Vector2.ZERO, 0.0, r), Color("#ffd447"), 3.0)
	FoeKit.eye(e, Vector2(0.45 * s, -0.3) * r, r * 0.24, Vector2(s, 0))
	return true
