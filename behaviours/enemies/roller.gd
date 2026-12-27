@tool
class_name RollerBrain
extends EnemyBrain
## A spiked wheel that rolls round the outline of the terrain, walls and ceilings too. Near you it
## stops, spins up on the spot, and tears off along the surface toward you.

@export_range(0, 2000, 10, "suffix:px") var near: float = 700.0
@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.4
@export_range(0, 3, 0.05, "suffix:s") var rev: float = 0.7
@export_range(0, 3000, 10, "suffix:px/s") var rush_speed: float = 760.0
@export_range(0, 5, 0.05, "suffix:s") var rush_time: float = 1.1


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	if not e.state.has("at"):
		var at: Dictionary = solids.nearest_edge(e.position, 900.0)
		if at.is_empty():
			return
		e.state.at = at
		e.state.way = 1 if randf() < 0.5 else -1
	var to: Vector2 = combat.player.position - e.position
	var rush: float = e.state.get("rush", 0.0)
	var v: float = speed
	e.tell = 0.0
	if rush > 0.0:
		e.state.rush = rush - delta
		v = rush_speed
		if e.state.rush <= 0.0:
			e.fire = every
	else:
		e.fire -= delta
		if to.length() > near or e.confused():
			e.fire = maxf(e.fire, rev + 0.2)
		if e.fire < rev:
			e.tell = 1.0 - maxf(0.0, e.fire) / rev
			v = 0.0
			e.state.way = solids.pick_way(e.state.at, signf(to.x) if to.x != 0.0 else 1.0)
			if e.fire <= 0.0:
				e.state.rush = rush_time
	var q: Dictionary = solids.edge_point(e.state.at)
	if v > 0.0:
		var before: Dictionary = (e.state.at as Dictionary).duplicate()
		solids.crawl(e.state.at, v * delta, e.state.way)
		q = solids.edge_point(e.state.at)
		if solids.has_point_fast(q.point + q.normal * 6.0) or not _inside(e, q.point):  # a dead end: turns back
			e.state.at = before
			e.state.way = -e.state.way
			q = solids.edge_point(before)
	e.state.spin = float(e.state.get("spin", 0.0)) + (v + e.tell * 1400.0) * delta / e.def.radius * e.state.way
	var want: Vector2 = q.point + q.normal * e.def.radius
	e.position = e.position.lerp(want, 1.0 - exp(-delta * 25.0)) if e.position.distance_to(want) < 120.0 else want


func _inside(e: Enemy, p: Vector2) -> bool:
	var room: Area = Area.current(e)
	return room == null or Rect2(Vector2.ZERO, room.size).grow(-10.0).has_point(p)


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("spin", 0.0)
	var pts: PackedVector2Array = []
	for i: int in 20:
		pts.append(Vector2.from_angle(a + TAU * i / 20.0) * r * (1.25 if i % 2 == 0 else 0.92))
	FoeKit.poly(e, pts, FoeKit.CREAM.darkened(0.15), 3.0)
	FoeKit.disc(e, Vector2.ZERO, r * 0.82, FoeKit.blink(col, e.tell), 3.0)
	for i: int in 4:
		e.draw_line(Vector2.ZERO, Vector2.from_angle(a + PI * i / 2.0) * r * 0.8, FoeKit.INK, 4.0)
	FoeKit.eye(e, Vector2.ZERO, r * 0.36, (Combat.current.player.position - e.position).normalized() if Combat.current != null else Vector2.RIGHT)
	return true
