@tool
class_name GliderBrain
extends EnemyBrain
## Sweeps back and forth over you in long passes, dipping in the middle of each, and drops a line of
## bombs as it goes over.

@export_range(0, 1000, 10, "suffix:px") var above: float = 300.0
@export_range(0, 2000, 10, "suffix:px") var pass_width: float = 620.0
@export var shot: ProjectileDef
@export_range(0, 2, 0.01, "suffix:s") var gap: float = 0.2
## Drops only this close (sideways) to being over you.
@export_range(0, 1000, 10, "suffix:px") var over: float = 260.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Vector2 = combat.player.position
	var to: Vector2 = p - e.position
	if to.length() > sight or e.confused():
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		return
	if not e.state.has("way"):
		e.state.way = signf(to.x) if to.x != 0.0 else 1.0
		e.state.turn = 0.0
	e.state.turn += delta
	if (e.position.x - p.x) * e.state.way > pass_width or e.state.turn > 5.0:  # (5 s: stuck on a wall)
		e.state.way = -e.state.way
		e.state.turn = 0.0
	var dip: float = 110.0 * (1.0 - minf(1.0, absf(to.x) / pass_width))
	var want: Vector2 = Vector2(e.state.way * speed, clampf((p.y - above + dip - e.position.y) * 2.5, -speed, speed))
	e.vel = e.vel.lerp(want, 1.0 - exp(-delta * 3.0))
	Motions.separate(e, combat.enemies, 120.0, 900.0, delta)
	e.fire -= delta
	if absf(to.x) < over and to.y > 0.0 and e.fire <= 0.0:
		e.shoot(shot, Vector2(e.vel.x * 0.35, 90.0), Vector2(0, e.def.radius * 0.5))
		e.fire = gap


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var flap: float = sin(t * 7.0 + e.clock) * r * 0.3
	e.draw_set_transform(Vector2.ZERO, clampf(e.vel.x / maxf(speed, 1.0), -1.0, 1.0) * 0.25)
	for s: float in [-1.0, 1.0]:  # a manta's wings
		FoeKit.poly(e, [Vector2(0, -r * 0.6), Vector2(s * r * 1.5, -r * 0.45 - flap), Vector2(s * r * 2.3, r * 0.1 - flap * 1.8),
			Vector2(s * r * 1.1, r * 0.35 - flap * 0.4), Vector2(0, r * 0.7)], col.darkened(0.25), 3.0)
	e.draw_line(Vector2(0, r * 0.5), Vector2(-e.vel.x * 0.05, r * 1.9), FoeKit.INK, 5.0)
	FoeKit.poly(e, [Vector2(0, -r), Vector2(r * 0.6, 0), Vector2(0, r * 0.85), Vector2(-r * 0.6, 0)], col, 3.0)
	FoeKit.eye(e, Vector2(0, r * 0.05), r * 0.3, Vector2.DOWN)
	e.draw_set_transform(Vector2.ZERO)
	return true
