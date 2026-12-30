@tool
class_name WreckerBrain
extends EnemyBrain
## The Odd. A little winch with a wrecking ball far too big for it. It flies over you and the ball swings after it on its chain; the ball smashes
## whatever it meets. It's the winch you kill. A Beast punch sends the ball the other way.

@export_range(10, 1000, 5, "suffix:px") var chain: float = 215.0
@export_range(5, 200, 1, "suffix:px") var ball: float = 44.0
@export_range(0, 5000, 10, "suffix:px/s²") var weight: float = 900.0


func draw_reach() -> float:
	return chain + ball


func _start(e: Enemy) -> void:
	e.state.p = e.position + Vector2(0, chain)
	e.state.v = Vector2.ZERO
	var b: EnemyPart = EnemyPart.make(e, ball, INF, _on_ball)
	e.state.ball = b


func _on_ball(part: EnemyPart, _dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	var e: Enemy = part.whole
	if source != null and source.breaks_shields:
		e.state.v += n * 1300.0
		Combat.current.add_shake(4.0)
	else:
		FoeKit.bounce_off(e, n)
	return 0.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	if not e.state.has("p"):
		_start(e)
	FoeKit.stunned(e, delta)
	var to: Vector2 = combat.player.position - e.position
	var want: Vector2 = to + Vector2(sin(e.clock * 2.5) * 330.0, -chain * 0.85)
	if not e.confused():
		e.vel += (want * 4.0).limit_length(speed * 5.0) * delta
	Motions.separate(e, combat.enemies, 300.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)
	var p: Vector2 = e.state.p
	var v: Vector2 = e.state.v
	v.y += weight * delta
	v *= exp(-delta * 0.25)
	var next: Vector2 = p + v * delta
	var off: Vector2 = next - e.position
	if off.length() > chain:
		next = e.position + off.normalized() * chain
	e.state.v = ((next - p) / maxf(delta, 0.0001)).limit_length(1500.0)
	e.state.p = next
	if BossBrain.piece_whole(e.state.ball):
		(e.state.ball as EnemyPart).position = next
	var at: Vector2 = combat.player.position - next
	if at.length() < ball + combat.player.radius() and not e.confused():
		combat.hurt_player(at.normalized())
	var solids: Solids = FoeKit.solids_of(e)
	if solids != null and (e.state.v as Vector2).length() > 420.0 and solids.has_point_fast(next + (e.state.v as Vector2).normalized() * ball):
		e.state.v = (e.state.v as Vector2) * -0.45
		combat.add_shake(4.0)
		combat.terrain_hit(next, ball * 2.0, 1.0, false, 5)
		Sfx.play(&"block", next)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var p: Vector2 = (e.state.get("p", e.position) as Vector2) - e.position
	var links: int = 9
	for i: int in links:
		var at: Vector2 = p * (i + 0.5) / links
		e.draw_arc(at, 8.0, 0.0, TAU, 12, FoeKit.INK, 8.0)
		e.draw_arc(at, 8.0, 0.0, TAU, 12, FoeArt.STEEL_LIGHT, 4.0)
	for i: int in 8:
		FoeArt.leaf(e, p + Vector2.from_angle(TAU * i / 8.0 + p.x * 0.01) * ball * 0.75, TAU * i / 8.0 + p.x * 0.01, ball * 0.55, ball * 0.4, FoeArt.STEEL_LIGHT)
	FoeKit.disc(e, p, ball, FoeArt.STEEL.lerp(Color.WHITE, clampf(float(e.state.get("block", 0.0)) / 0.12, 0.0, 1.0)), 5.0)
	e.draw_arc(p, ball * 0.68, -2.6, -1.4, 10, FoeArt.STEEL_LIGHT, 7.0)
	for s: float in [-1.0, 1.0]:
		var w: float = r * absf(cos(t * 33.0 + s)) + 3.0
		e.draw_line(Vector2(s * r, -r * 0.4), Vector2(s * r, -r * 1.1), FoeKit.INK, 6.0)
		e.draw_line(Vector2(s * r - w, -r * 1.1), Vector2(s * r + w, -r * 1.1), FoeKit.INK, 7.0)
	FoeArt.box(e, Vector2.ZERO, Vector2(1.05, 0.7) * r, col, clampf(e.vel.x * 0.0008, -0.3, 0.3), 4.0)
	FoeKit.eye(e, Vector2(0, -0.05) * r, r * 0.45, Combat.current.player.position - e.position, FoeKit.INK)
	return true
