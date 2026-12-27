@tool
class_name WardenBrain
extends EnemyBrain
## Doesn't fight: it hangs back and shields the enemies near it (they take a fifth of the damage;
## heavies go through). Lines show who it's shielding. It runs from you.

@export_range(0, 2000, 10, "suffix:px") var reach: float = 380.0
@export_range(1, 20, 1) var most: int = 4
@export_range(0, 2000, 10, "suffix:px") var keep: float = 480.0


func draw_reach() -> float:
	return reach


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	e.state.look_t = float(e.state.get("look_t", 0.0)) - delta
	if e.state.look_t <= 0.0:
		e.state.look_t = 0.4
		var near: Array[Enemy] = combat.enemies.filter(func(o: Enemy) -> bool:
			return o != e and o.alive() and not o is TentacleTarget and not o is Breakable and not o.def.brain is WardenBrain and o.position.distance_to(e.position) < reach)
		near.sort_custom(func(a: Enemy, b: Enemy) -> bool: return a.max_hp > b.max_hp)
		e.state.links = near.slice(0, most)
	var links: Array = e.state.get("links", []).filter(func(o: Variant) -> bool: return is_instance_valid(o) and (o as Enemy).alive())
	e.state.links = links
	var mid: Vector2 = Vector2.ZERO
	for o: Enemy in links:
		o.ward = 0.3
		mid += o.position / links.size()
	if to.length() < keep:
		e.vel -= to.normalized() * speed * 3.0 * delta
	elif not links.is_empty() and mid.distance_to(e.position) > reach * 0.5:
		Motions.seek(e, mid - e.position, speed, 2.5, delta)
	elif links.is_empty():  # nobody: goes to find someone
		var other: Enemy = null
		for o: Enemy in combat.enemies:
			if o != e and o.alive() and not o is TentacleTarget and not o is Breakable and not o.def.brain is WardenBrain and (other == null
					or o.position.distance_squared_to(e.position) < other.position.distance_squared_to(e.position)):
				other = o
		if other != null:
			Motions.seek(e, other.position - e.position, speed, 2.5, delta)
	e.vel += Vector2(0, cos(e.clock * 2.0)) * 40.0 * delta
	Motions.cap(e, speed, 1.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for o: Variant in e.state.get("links", []):
		if is_instance_valid(o) and (o as Enemy).alive():
			var to: Vector2 = (o as Enemy).position - e.position
			e.draw_line(Vector2.ZERO, to, Color(Enemy.WARD_COLOR, 0.25), 7.0)
			e.draw_line(Vector2.ZERO, to, Color(Enemy.WARD_COLOR, 0.8), 2.0)
			e.draw_circle(to * fmod(t * 0.9, 1.0), 5.0, Enemy.WARD_COLOR)
	for i: int in 3:  # three plates turning round a crystal
		var a: float = t * 0.9 + TAU * i / 3.0
		e.draw_arc(Vector2.ZERO, r * 1.35, a - 0.7, a + 0.7, 12, FoeKit.INK, 12.0)
		e.draw_arc(Vector2.ZERO, r * 1.35, a - 0.66, a + 0.66, 12, Enemy.WARD_COLOR, 6.0)
	FoeKit.poly(e, [Vector2(0, -r * 1.05), Vector2(r * 0.65, -r * 0.2), Vector2(r * 0.4, r * 0.8), Vector2(-r * 0.4, r * 0.8), Vector2(-r * 0.65, -r * 0.2)], col, 3.0)
	FoeKit.eye(e, Vector2(0, r * 0.05), r * 0.34, Vector2.DOWN)
	return true
