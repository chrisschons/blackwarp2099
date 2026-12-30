@tool
class_name MimicBrain
extends EnemyBrain
## The Odd. Your shadow, on the other side. It goes left as you go right, up as you go up, and shoots exactly when you shoot. It only knows what you know: line it up
## with terrain, or stop shooting.

@export var shot: ProjectileDef
@export_range(0, 3000, 10, "suffix:px/s") var shot_speed: float = 420.0
@export_range(0, 2000, 10, "suffix:px") var across: float = 520.0
@export_range(0.02, 5, 0.01, "suffix:s") var every: float = 0.28


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	var to: Vector2 = p.position - e.position
	if not e.state.has("mid"):
		e.state.mid = p.position.x - FoeArt.side_of(to) * across * 0.5
		e.state.off = randf_range(-90.0, 90.0)
	e.state.mid = lerpf(e.state.mid, p.position.x - FoeArt.side_of(to) * across * 0.5, 1.0 - exp(-delta * 0.7))
	var want: Vector2 = Vector2(2.0 * float(e.state.mid) - p.position.x, p.position.y + float(e.state.off)) - e.position
	e.vel = e.vel.lerp((want * 7.0).limit_length(speed), 1.0 - exp(-delta * 9.0))
	FoeKit.turn_to(e, to.x, delta)
	e.fire = maxf(0.0, e.fire - delta)
	var mine: bool = Input.is_action_pressed("primary") or Input.is_action_pressed("special")
	e.tell = 0.6 if mine else 0.0
	if e.fire <= 0.0 and not e.confused() and (mine or Input.is_action_just_pressed("beast")) and to.length() < sight:
		e.fire = every
		e.shoot(shot, to.normalized().rotated(randf_range(-0.04, 0.04)) * shot_speed, to.normalized() * e.def.radius)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	for i: int in 5:  # it isn't quite there
		var u: float = fmod(t * 0.9 + i * 0.2, 1.0)
		e.draw_circle(Vector2(-s * r * (0.6 + u * 1.7), sin(t * 5.0 + i * 2.0) * r * 0.5), r * 0.35 * (1.0 - u), Color(FoeKit.INK, 0.8))
	e.draw_set_transform(Vector2.ZERO, clampf(e.vel.y * 0.0006, -0.3, 0.3) * s, Vector2(s, 1.0))
	FoeKit.poly(e, FoeArt.put([Vector2(-1.3, 0.05), Vector2(-0.6, -0.25), Vector2(0.7, -0.3), Vector2(1.55, 0.05), Vector2(1.15, 0.5), Vector2(-0.5, 0.6)], Vector2.ZERO, 0.0, r), col.darkened(0.45), 3.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-0.4, -0.2), Vector2(-0.35, -0.9), Vector2(0.3, -0.95), Vector2(0.35, -0.2)], Vector2.ZERO, 0.0, r), col, 3.0)
	FoeKit.disc(e, Vector2(0.05, -1.25) * r, r * 0.38, col, 3.0)
	e.draw_line(Vector2(0.1, -1.28) * r, Vector2(0.42, -1.28) * r, Color.WHITE, 6.0)
	e.draw_circle(Vector2(1.05, 0.05) * r, r * 0.12, Color.WHITE)
	e.draw_line(Vector2(0.1, -0.55) * r, Vector2(1.25, -0.5) * r, FoeKit.INK, 9.0)
	e.draw_line(Vector2(0.1, -0.55) * r, Vector2(1.2, -0.5) * r, col, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
