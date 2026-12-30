@tool
class_name BubblerBrain
extends CycleBrain
## The Odd. A frog-faced diver bell that blows big slow bubbles. One that touches you swallows you, and carries you up and up till you mash your way out;
## meanwhile it takes its time and spits. You can pop the bubbles.

@export_range(1, 10, 1) var bubbles: int = 2
@export_range(1, 60, 1) var presses: int = 7
@export_range(0, 2000, 5, "suffix:px/s") var rises: float = 110.0


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	if Combat.current.player.grip.held_by(e):
		FoeKit.fan(e, shot, 3, 0.5, shot_speed, to.normalized(), to.normalized() * e.def.radius)
		return 0.0
	for i: int in bubbles:
		var part: EnemyPart = EnemyPart.make(e, 34.0, 5.0, Callable(), _pop)
		part.position = e.position + to.normalized() * e.def.radius * 1.4
		part.vel = to.normalized().rotated((i - (bubbles - 1) * 0.5) * 0.7) * 250.0
		var list: Array = e.state.get("air", [])
		list.append(part)
		e.state.air = list
	Sfx.play(&"release", e.position)
	return 0.0


func _pop(part: EnemyPart) -> void:
	Combat.current.fx.ring(part.position, 40.0, part.def.color)
	Combat.current.fx.sparks(part.position, Color.WHITE, 8, 0.8)


func always(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)
	var p: Player = combat.player
	if p.grip.held_by(e):
		p.move_and_collide(Vector2(sin(e.clock * 3.0) * 30.0, -rises) * delta)
		p.velocity = Vector2.ZERO
	var list: Array = (e.state.get("air", []) as Array).filter(BossBrain.piece_whole)
	for b: EnemyPart in list:
		b.vel = b.vel.lerp((p.position - b.position).normalized() * 85.0 + Vector2(0, sin(e.clock * 2.0 + b.position.x * 0.01) * 25.0), 1.0 - exp(-delta * 1.1))
		b.position += b.vel * delta
		b.state.age = float(b.state.get("age", 0.0)) + delta
		if b.position.distance_to(p.position) < 34.0 + p.radius() and not e.confused() and p.hurt <= 0.0:
			if HeldLook.grab(e, HeldLook.Kind.BUBBLE, presses, 4.0, e.def.color.lightened(0.4)):
				b.queue_free()
				b.dead = INF
		elif b.state.age > 8.0:
			b.dead = INF
			b.queue_free()
	e.state.air = list.filter(BossBrain.piece_whole)


func draw_reach() -> float:
	return 900.0


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	for b: Variant in e.state.get("air", []):
		if BossBrain.piece_whole(b):
			var at: Vector2 = (b as EnemyPart).position - e.position
			var wob: float = 1.0 + 0.06 * sin(t * 6.0 + at.x * 0.02)
			e.draw_circle(at, 34.0 * wob, Color(col.lightened(0.5), 0.35))
			e.draw_arc(at, 34.0 * wob, 0.0, TAU, 28, FoeKit.INK, 6.0)
			e.draw_arc(at, 34.0 * wob, 0.0, TAU, 28, col.lightened(0.5), 3.0)
			e.draw_arc(at, 24.0, -2.5, -1.5, 8, Color.WHITE, 5.0)
	var puff: float = 1.0 + 0.2 * e.tell
	for leg: float in [-1.0, 1.0]:
		FoeKit.limb(e, [Vector2(leg * 0.5, 0.6) * r, Vector2(leg * 1.1, 0.95 + 0.1 * sin(t * 4.0)) * r, Vector2(leg * 0.7, 1.4) * r], r * 0.18, r * 0.13, col.darkened(0.3))
	FoeKit.poly(e, FoeArt.put([Vector2(-1.05, 0.1), Vector2(-0.8, -0.55), Vector2(-0.2, -0.75), Vector2(0.4, -0.7), Vector2(1.0, -0.3), Vector2(1.1, 0.2), Vector2(0.7, 0.8), Vector2(-0.7, 0.8)] if s > 0.0 else [Vector2(1.05, 0.1), Vector2(0.8, -0.55), Vector2(0.2, -0.75), Vector2(-0.4, -0.7), Vector2(-1.0, -0.3), Vector2(-1.1, 0.2), Vector2(-0.7, 0.8), Vector2(0.7, 0.8)], Vector2.ZERO, 0.0, r * puff), col, 4.0)
	FoeKit.disc(e, Vector2(0.35 * s, 0.45) * r, r * 0.42 * (0.7 + 0.9 * e.tell), FoeKit.CREAM, 4.0)
	FoeKit.eye(e, Vector2(-0.05 * s, -0.8) * r, r * 0.34, Combat.current.player.position - e.position)
	FoeKit.eye(e, Vector2(0.6 * s, -0.72) * r, r * 0.34, Combat.current.player.position - e.position)
	FoeKit.disc(e, Vector2(1.08 * s, 0.05) * r, r * (0.2 + 0.18 * e.tell), FoeArt.FLESH, 4.0)
	return true
