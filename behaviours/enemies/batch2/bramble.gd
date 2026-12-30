@tool
class_name BrambleBrain
extends CycleBrain
## The Overgrowth. A thorny hedge-pig. It stamps, and a vine grows through the air to where you are, spike by spike, and stays a while:
## the longer the fight, the smaller the room.

@export_range(1, 40, 1) var spikes: int = 11
@export_range(10, 300, 1, "suffix:px") var apart: float = 54.0
@export_range(0.01, 1, 0.01, "suffix:s") var grows: float = 0.07
@export_range(0.1, 20, 0.1, "suffix:s") var lasts: float = 3.4


func begin(e: Enemy, combat: Combat, to: Vector2) -> float:
	e.state.tip = e.position + to.normalized() * e.def.radius
	e.state.a = to.angle() + (0.7 if randf() < 0.5 else -0.7)
	e.state.next = 0.0
	combat.add_shake(3.0)
	Sfx.play(&"beast_shockwave", e.position)
	return grows * spikes


func act(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	Motions.brake(e, 6.0, delta)
	e.state.next -= delta
	var solids: Solids = FoeKit.solids_of(e)
	while e.state.next <= 0.0:
		e.state.next += grows
		var want: Vector2 = combat.player.position - e.state.tip
		e.state.a = rotate_toward(e.state.a, want.angle(), 0.5)
		e.state.tip += Vector2.from_angle(e.state.a) * apart
		if solids != null and solids.has_point_fast(e.state.tip):
			stop(e)
			return
		FoeHazard.leave(e, FoeHazard.Kind.THORNS, e.state.tip, 34.0, lasts, FoeArt.LEAF, { "arm": 0.4 })


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	for i: int in 11:  # the thorny back
		var a: float = lerpf(-PI * 0.98, -0.25, i / 10.0)
		var d: Vector2 = Vector2(cos(a) * s, sin(a))
		FoeArt.leaf(e, d * r * 0.7, d.angle(), r * (0.95 + 0.25 * e.tell + 0.07 * sin(t * 5.0 + i)), r * 0.38, FoeArt.LEAF.darkened(0.2 * (i % 2)))
	FoeKit.poly(e, FoeArt.put([Vector2(-0.95, 0.35), Vector2(-0.8, -0.45), Vector2(0, -0.8), Vector2(0.7, -0.4), Vector2(1.5 * 0.95, 0.25), Vector2(0.8, 0.6), Vector2(-0.6, 0.65)] if s > 0.0 else [Vector2(0.95, 0.35), Vector2(0.8, -0.45), Vector2(0, -0.8), Vector2(-0.7, -0.4), Vector2(-1.42, 0.25), Vector2(-0.8, 0.6), Vector2(0.6, 0.65)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 4.0)
	FoeKit.disc(e, Vector2(1.42 * s, 0.22) * r, r * 0.15, FoeKit.INK)
	FoeKit.eye(e, Vector2(0.72 * s, -0.02) * r, r * 0.2, Combat.current.player.position - e.position)
	for i: int in 3:
		var lift: float = maxf(0.0, sin(t * 9.0 + i * 2.0)) * 0.2 + (0.5 * e.tell if i == 2 else 0.0)
		FoeKit.disc(e, Vector2((-0.5 + i * 0.5) * s, 0.75 - lift) * r, r * 0.17, col.darkened(0.3), 3.0)
	return true
