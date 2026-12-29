@tool
class_name ConductorHelperBrain
extends EnemyBrain
## One of a Conductor's helpers: it flies to its place in the ring, and the Conductor says when it
## shoots (ConductorBrain). Without one it falls apart.

const ALONE: float = 0.4


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return 300.0


func think(e: Enemy, _combat: Combat, delta: float) -> void:
	var host: Variant = e.state.get("host")
	if host == null or not is_instance_valid(host) or not (host as Enemy).alive():
		e.state.alone = float(e.state.get("alone", 0.0)) + delta
		e.tell = 0.0
		if e.state.alone > ALONE:
			e.die()
		return
	e.state.alone = 0.0
	var h: Enemy = host
	var to: Vector2 = (h.def.brain as ConductorBrain).place_of(h, e.state.place) - e.position
	e.position += to * (1.0 - exp(-9.0 * delta)) + e.vel * delta
	e.vel *= exp(-6.0 * delta)
	if h.state.get("doing", 0) == ConductorBrain.Doing.CIRCLE:
		e.tell = 0.0
		e.aim = h.aim
	var solids: Solids = FoeKit.solids_of(e)
	if solids != null:
		e.position = solids.push_out(e.position, e.def.radius)


func died(e: Enemy, combat: Combat) -> void:
	combat.fx.sparks(e.position, e.def.color, 6, 0.8)


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	var hot: Color = FoeKit.blink(col, e.tell)
	if e.tell > 0.0:
		FoeKit.aim_line(e, e.aim * r, e.aim * 270.0, e.tell, e.def.color)
	e.draw_set_transform(Vector2.ZERO, e.aim.angle())
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, [Vector2(r * 0.2, s * r * 0.5), Vector2(-r * 1.25, s * r * 1.35), Vector2(-r * 0.6, s * r * 0.3)], FoeKit.CREAM, 3.0)
	FoeKit.poly(e, [Vector2(r * 0.5, -r * 0.35), Vector2(r * (1.45 - 0.3 * e.tell), -r * 0.35), Vector2(r * (1.45 - 0.3 * e.tell), r * 0.35), Vector2(r * 0.5, r * 0.35)], Color("#8d98a8"), 3.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.85, hot, 3.0)
	FoeKit.eye(e, Vector2(r * 0.15, 0), r * 0.42, Vector2.RIGHT)
	e.draw_set_transform(Vector2.ZERO)
	return true
