@tool
class_name LeechBrain
extends EnemyBrain
## The Odd. A fat little lamprey. It wriggles in on you in a curve, latches on and hangs there drinking: you can't move till you've mashed it off, and
## while it drinks it swells. The more it's had, the more it takes to kill.

@export_range(1, 60, 1) var presses: int = 6
@export_range(0, 20, 0.1, "suffix:s") var holds: float = 3.5
@export_range(0, 5, 0.1, "suffix:s") var dizzy: float = 1.6
@export_range(0.1, 5, 0.05, "suffix:s") var sips: float = 1.05


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var p: Player = combat.player
	var to: Vector2 = p.position - e.position
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 2.0, delta)
		return
	if e.state.get("on", false):
		if not p.grip.held_by(e):
			e.state.on = false
			e.state.stun = dizzy
			e.vel = Vector2.from_angle(randf() * TAU) * 700.0
			return
		e.position = p.position + Vector2(float(p.face) * 4.0, 22.0)
		p.velocity = Vector2.ZERO
		e.vel = Vector2.ZERO
		e.state.fat = minf(1.0, float(e.state.get("fat", 0.0)) + delta * 0.3)
		e.hp = minf(e.max_hp * 2.0, e.hp + 6.0 * delta)
		e.state.sip = float(e.state.get("sip", 0.3)) - delta
		if e.state.sip <= 0.0:
			e.state.sip = sips
			combat.hurt_player(Vector2.UP)
			e.position = p.position + Vector2(0, 22)
		return
	e.vel += to.normalized().rotated(sin(e.clock * 3.0) * 0.9) * speed * 4.0 * delta
	Motions.separate(e, combat.enemies, 90.0, 800.0, delta)
	Motions.cap(e, speed, 1.0)
	if to.length() < e.def.radius + p.radius() + 8.0 and not e.confused() and not p.dead and p.grip.grab(e, presses, holds):
		e.state.on = true
		e.state.sip = 0.3
		combat.add_shake(3.0)
		Sfx.play(&"enemy_tell", e.position)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius * (1.0 + 0.5 * float(e.state.get("fat", 0.0)))
	var on: bool = e.state.get("on", false)
	var d: Vector2 = Vector2.UP if on else e.vel.normalized()
	if d == Vector2.ZERO:
		d = Vector2.RIGHT
	var pts: PackedVector2Array = [d * r * 0.4]
	for i: int in range(1, 9):
		pts.append(-d * i * r * 0.42 + d.orthogonal() * sin(t * (20.0 if on else 11.0) - i * 0.9) * r * 0.09 * i)
	FoeKit.limb(e, pts, r * 0.85, r * 0.22, col, 3.0)
	for i: int in 4:
		e.draw_circle(pts[i * 2 + 1], r * 0.2 * (1.0 - i * 0.18), col.darkened(0.35))
	FoeKit.disc(e, d * r * 0.55, r * 0.72, FoeArt.FLESH, 3.0)
	FoeKit.disc(e, d * r * 0.62, r * 0.46, Color("#3a0d1e"), 2.0)
	for i: int in 7:
		var a: Vector2 = Vector2.from_angle(TAU * i / 7.0 + t * 2.0)
		e.draw_line(d * r * 0.62 + a * r * 0.48, d * r * 0.62 + a * r * 0.2, FoeKit.CREAM, 3.0)
	FoeKit.dizzy(e, r * 1.4, t)
	return true
