@tool
class_name AxemanBrain
extends CycleBrain
## The Loud. A flying punk with a guitar that's also a gun. He windmills his arm, and lets out a power chord: a fat wave
## straight ahead with picks flying out of it.

@export_range(0, 20, 1) var picks: int = 5


func begin(e: Enemy, combat: Combat, to: Vector2) -> float:
	var d: Vector2 = to.normalized()
	SonicWave.sing(e, e.position + d * e.def.radius * 2.0, to.angle(), 0.3, 480.0, 760.0, e.def.color, { "lines": 4, "thick": 8.0, "wobble": 10.0, "pitch": 26.0 })
	FoeKit.fan(e, shot, picks, 0.9, shot_speed, d, d * e.def.radius * 2.0)
	e.vel -= d * 260.0
	e.state.strum = 1.0
	combat.add_shake(2.0)
	return 0.0


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	e.state.strum = move_toward(float(e.state.get("strum", 0.0)), 0.0, delta * 3.0)
	FoeKit.turn_to(e, to.x, delta)
	e.aim = to.normalized()


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	FoeArt.trooper(e, Vector2.ZERO, r, s, Color("#3a3346") if e.flash <= 0.0 else Color.WHITE, FoeKit.CREAM, t)
	for i: int in 5:  # a mohawk
		FoeArt.leaf(e, Vector2((0.36 - i * 0.16) * s, -1.18) * r, -PI / 2.0 - s * (0.5 - i * 0.05 - 0.32 * i), r * 0.75, r * 0.3, col)
	var aim: float = e.aim.angle()
	FoeArt.guitar(e, Vector2(0, r * 0.25), aim, r * 0.62, col, true, maxf(e.tell * 0.8, float(e.state.get("strum", 0.0))))
	var swing: float = -PI / 2.0 + s * (TAU * smoothstep(0.0, 1.0, e.tell) + 1.4 * (1.0 - e.tell))
	var hand: Vector2 = Vector2(0.1 * s, -0.25) * r + Vector2.from_angle(swing) * r * 0.85
	FoeKit.limb(e, [Vector2(0.1 * s, -0.25) * r, hand], r * 0.16, r * 0.17, Color("#3a3346"))
	return true
