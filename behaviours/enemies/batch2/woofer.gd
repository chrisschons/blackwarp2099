@tool
class_name WooferBrain
extends CycleBrain
## The Loud. A speaker cabinet stomping about on two legs. Its cone sucks in, then thumps: one wide slow wave that throws you
## back a long way. Get behind it: it only plays forward.

@export_range(0, 3000, 10, "suffix:px/s") var shove: float = 900.0
@export_range(0, 3.1, 0.05, "suffix:rad") var arc: float = 0.8


func wind(e: Enemy, _combat: Combat, to: Vector2) -> void:
	e.state.face = to.angle()


func winding(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)
	if e.tell < 0.7:
		e.state.face = rotate_toward(e.state.face, to.angle(), 1.6 * delta)


func begin(e: Enemy, combat: Combat, _to: Vector2) -> float:
	SonicWave.sing(e, e.position, e.state.face, arc, 340.0, 640.0, e.def.color, { "r": e.def.radius, "lines": 5, "thick": 10.0, "wobble": 9.0, "pitch": 7.0, "push": shove })
	e.state.beat = 1.0
	e.vel = -Vector2.from_angle(e.state.face) * 260.0
	combat.add_shake(4.0)
	Sfx.play(&"beast_shockwave", e.position)
	return 0.0


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	e.state.beat = move_toward(float(e.state.get("beat", 0.0)), 0.0, delta * 3.0)
	if e.tell <= 0.0:
		e.state.face = rotate_toward(float(e.state.get("face", to.angle())), to.angle(), 2.4 * delta)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var d: Vector2 = Vector2.from_angle(float(e.state.get("face", 0.0)))
	var beat: float = e.state.get("beat", 0.0)
	var step: float = sin(t * 7.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.limb(e, [Vector2(s * r * 0.5, r * 0.9), Vector2(s * r * 0.75, r * 1.3 - maxf(0.0, step * s) * r * 0.2), Vector2(s * r * 0.55 + d.x * r * 0.2, r * 1.75 - maxf(0.0, step * s) * r * 0.35)], r * 0.13, r * 0.16, FoeArt.STEEL)
	FoeArt.box(e, Vector2.ZERO, Vector2(r * 0.95, r * 1.15) * (1.0 + 0.08 * beat - 0.05 * e.tell), FoeKit.blink(col.darkened(0.45), e.tell), 0.0, 5.0)
	FoeArt.cone(e, Vector2(0, r * 0.28) + d * r * (0.12 + 0.25 * beat - 0.15 * e.tell), r * 0.72, col, beat)
	FoeArt.cone(e, Vector2(-r * 0.42, -r * 0.72), r * 0.25, FoeKit.CREAM, 0.0)
	FoeArt.cone(e, Vector2(r * 0.42, -r * 0.72), r * 0.25, FoeKit.CREAM, 0.0)
	for s: float in [-1.0, 1.0]:  # cross
		e.draw_line(Vector2(s * r * 0.75, -r * 1.12), Vector2(s * r * 0.12, -r * 0.92), FoeKit.INK, 6.0)
	return true
