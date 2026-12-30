@tool
class_name BomberBrain
extends EnemyBrain
## The Fleet. A fat little plane. It flies straight across above you with its doors open, turns round out of sight, and comes back the other way, lower.

@export var shot: ProjectileDef
@export_range(0, 1000, 10, "suffix:px") var high: float = 260.0
@export_range(0, 3000, 10, "suffix:px") var past: float = 820.0
@export_range(0.05, 5, 0.01, "suffix:s") var drops_every: float = 0.24


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("way"):
		e.state.way = FoeArt.side_of(to)
	if signf(to.x) != e.state.way and absf(to.x) > past:
		e.state.way = -e.state.way
		e.state.low = 1.0 - float(e.state.get("low", 0.0))
	FoeKit.turn_to(e, e.state.way, delta)
	var y: float = to.y - high * (1.0 - 0.35 * float(e.state.get("low", 0.0)))
	e.vel.x = lerpf(e.vel.x, float(e.state.way) * speed, 1.0 - exp(-delta * 2.5))
	e.vel.y = lerpf(e.vel.y, clampf(y * 1.6, -160.0, 160.0), 1.0 - exp(-delta * 3.0))
	e.vel *= exp(delta * 3.0)  # (it doesn't coast to a stop)
	e.tell = clampf(1.0 - (absf(to.x) - 380.0) / 220.0, 0.0, 0.99) if absf(to.x) > 380.0 else 0.0
	e.fire -= delta
	if absf(to.x) < 380.0 and to.y > 40.0 and e.fire <= 0.0 and not e.confused():
		e.fire = drops_every
		e.shoot(shot, Vector2(e.vel.x * 0.35, 60.0), Vector2(0, e.def.radius))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	e.draw_set_transform(Vector2.ZERO, clampf(e.vel.y * 0.0015, -0.3, 0.3) * s, Vector2(s, 1.0))
	FoeKit.poly(e, FoeArt.put([Vector2(-1.5, -0.2), Vector2(-2.1, -1.1), Vector2(-1.6, -1.1), Vector2(-0.9, -0.4)], Vector2.ZERO, 0.0, r), col.darkened(0.3), 4.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-1.8, -0.15), Vector2(-0.9, -0.62), Vector2(0.6, -0.72), Vector2(1.35, -0.35), Vector2(1.55, 0.1), Vector2(1.1, 0.55), Vector2(-0.7, 0.6)], Vector2.ZERO, 0.0, r), col, 4.0)
	var doors: float = 1.0 if absf(Combat.current.player.position.x - e.position.x) < 400.0 else e.tell
	for x: float in [-0.55, 0.45]:
		e.draw_line(Vector2(x, 0.55) * r, Vector2(x + signf(x) * 0.25 * doors, 0.55 + 0.45 * doors) * r, FoeKit.INK, 6.0)
	FoeKit.poly(e, FoeArt.put([Vector2(0.5, -0.66), Vector2(0.95, -0.5), Vector2(1.25, -0.2), Vector2(0.5, -0.2)], Vector2.ZERO, 0.0, r), Color("#7fe3ff"), 3.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.75, 0.05), Vector2(0.45, 0.0), Vector2(0.2, 0.3), Vector2(-0.95, 0.36)], Vector2.ZERO, 0.0, r), col.darkened(0.4), 3.0)
	var w: float = r * 0.8 * cos(t * 37.0)
	e.draw_line(Vector2(1.62 * r, -w), Vector2(1.62 * r, w), FoeKit.INK, 7.0)
	FoeKit.disc(e, Vector2(1.58, 0.05) * r, r * 0.16, Color("#ff4f5e"), 3.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
