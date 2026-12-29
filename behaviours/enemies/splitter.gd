@tool
class_name SplitterBrain
extends EnemyBrain
## A tumbling crystal: drifts in a straight line, bounces off the terrain and leans a little toward
## you each time. Broken, it's `count` smaller ones; the smallest come after you (SplitterShardBrain).

@export var breaks_into: EnemyDef
@export_range(0, 8, 1) var count: int = 3
@export_range(0, 1, 0.05) var lean: float = 0.45


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if e.vel.length() < 1.0:
		e.vel = Vector2.from_angle(randf() * TAU) * speed
	e.vel = e.vel.normalized() * move_toward(e.vel.length(), speed, 500.0 * delta)
	e.state.a = float(e.state.get("a", 0.0)) + e.vel.x * delta / maxf(e.def.radius, 1.0) * 0.8
	var next: Vector2 = e.position + e.vel * delta
	if solids != null:
		var out: Vector2 = solids.push_out(next, e.def.radius)
		if out.distance_to(next) > 0.5:
			var n: Vector2 = (out - next).normalized()
			if e.vel.dot(n) < 0.0:
				e.vel = e.vel.bounce(n)
			var to: Vector2 = combat.player.position - e.position
			if to.length() < sight and not e.confused():
				var turned: Vector2 = e.vel.normalized().lerp(to.normalized(), lean)
				if turned.dot(n) > 0.05:
					e.vel = turned.normalized() * e.vel.length()
		next = out
	e.position = next
	FoeKit.keep_in(e, e.def.radius)


func died(e: Enemy, _combat: Combat) -> void:
	Sfx.play(&"ice_shatter", e.position)
	if breaks_into == null:
		return
	var turn: float = randf() * TAU
	for i: int in count:
		var d: Vector2 = Vector2.from_angle(turn + TAU * i / count)
		spawn(e, breaks_into, e.position + d * e.def.radius * 0.6, d * speed * 2.0)


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	e.draw_set_transform(Vector2.ZERO, e.state.get("a", 0.0))
	var tips: PackedVector2Array = []
	for i: int in 7:
		tips.append(Vector2.from_angle(TAU * i / 7.0) * r * ([1.15, 0.85, 1.05, 0.95, 1.2, 0.8, 1.0][i] as float))
	FoeKit.poly(e, tips, col, 3.0)
	var mid: Vector2 = Vector2(r * 0.12, -r * 0.1)
	for i: int in 7:  # facets
		if i % 2 == 0:
			e.draw_colored_polygon([mid, tips[i] * 0.94, tips[(i + 1) % 7] * 0.94], Color(1, 1, 1, 0.22) if i < 3 else Color(0, 0, 0, 0.25))
		e.draw_line(mid, tips[i], FoeKit.INK, 2.0)
	e.draw_circle(mid, r * 0.2, Color.WHITE)
	e.draw_set_transform(Vector2.ZERO)
	return true
