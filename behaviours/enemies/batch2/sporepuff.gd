@tool
class_name SporepuffBrain
extends CycleBrain
## The Overgrowth. A puffball drifting about on nothing. Close to you it swells and puffs out a stinking cloud; killed, it bursts
## into more. Pop it from far off.

@export_range(0, 12, 1) var clouds: int = 3


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < 240.0


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	for i: int in clouds:
		FoeHazard.leave(e, FoeHazard.Kind.CLOUD, e.position, 62.0, 3.2, e.def.color, { "vel": to.normalized().rotated((i - 1) * 0.8) * 260.0, "arm": 0.3 })
	e.vel = -to.normalized() * 300.0
	Sfx.play(&"release", e.position)
	return 0.0


func died(e: Enemy, _combat: Combat) -> void:
	for i: int in clouds + 1:
		FoeHazard.leave(e, FoeHazard.Kind.CLOUD, e.position, 54.0, 2.4, e.def.color, { "vel": Vector2.from_angle(TAU * i / (clouds + 1) + 0.6) * 190.0, "arm": 0.5 })


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius * (1.0 + 0.3 * e.tell + 0.04 * sin(t * 3.0))
	for i: int in 5:
		var x: float = (i - 2) * r * 0.28
		var root: PackedVector2Array = [Vector2(x, r * 0.7), Vector2(x + sin(t * 3.0 + i) * 6.0, r * 1.3), Vector2(x + sin(t * 3.0 + i - 0.8) * 12.0, r * 1.8)]
		FoeKit.limb(e, root, 4.0, 2.0, FoeArt.STEM, 2.0)
	FoeKit.disc(e, Vector2.ZERO, r, FoeKit.blink(col, e.tell), 4.0)
	for i: int in 9:
		var a: float = i * 2.4
		e.draw_circle(Vector2.from_angle(a) * r * 0.78 * sqrt(fmod(i * 0.41, 1.0)), r * 0.13, col.darkened(0.3))
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * r * 0.35, r * 0.1), r * 0.24, Combat.current.player.position - e.position, col.darkened(0.4))
	FoeKit.disc(e, Vector2(0, r * 0.55), r * 0.14 * (1.0 + 2.0 * e.tell), FoeArt.FLESH, 3.0)
	return true
