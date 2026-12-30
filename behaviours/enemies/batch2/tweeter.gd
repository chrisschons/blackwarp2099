@tool
class_name TweeterBrain
extends CycleBrain
## The Loud. A little bird with a speaker for a face. It hops round you and chirps: quick, narrow waves, one after another.

@export_range(1, 10, 1) var chirps: int = 3
@export_range(0.05, 1, 0.01, "suffix:s") var gap: float = 0.2


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.circle(e, to, keep, speed, 2.4, 3.0, delta)
	e.vel.y += (absf(sin(e.clock * 6.0)) - 0.6) * 500.0 * delta  # (hops)
	Motions.separate(e, combat.enemies, 90.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.a = to.angle()
	return gap * chirps


func act(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)
	for i: int in chirps:
		if passes(e, gap * (i + 0.5), delta):
			e.state.beat = 1.0
			SonicWave.sing(e, e.position, e.state.a, 0.17, 520.0, 620.0, e.def.color, { "r": e.def.radius, "thick": 4.0, "wobble": 3.0, "pitch": 40.0 })
			Sfx.play(&"enemy_shot", e.position)


func always(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	e.state.beat = move_toward(float(e.state.get("beat", 0.0)), 0.0, delta * 6.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var p: Vector2 = Combat.current.player.position - e.position
	var s: float = FoeArt.side_of(p)
	var flap: float = sin(t * 26.0)
	for w: float in [-0.5, 0.35]:
		FoeArt.leaf(e, Vector2(-0.3 * s * r, 0), (PI if s > 0.0 else 0.0) + s * (w + 0.6 * flap), r * 1.7, r * 0.8, col.darkened(0.3))
	FoeKit.disc(e, Vector2.ZERO, r, FoeKit.blink(col, e.tell), 3.0)
	for i: int in 3:
		FoeArt.leaf(e, Vector2(0, -r * 0.8), -PI / 2.0 + (i - 1) * 0.5, r * 0.8, r * 0.3, col.lightened(0.2))
	FoeArt.cone(e, p.normalized() * r * 0.42, r * 0.68, FoeKit.CREAM, maxf(e.tell * 0.6, float(e.state.get("beat", 0.0))))
	return true
