@tool
class_name SeedlingBrain
extends EnemyBrain
## The Overgrowth. A seed with a propeller. It flies at you with its friends; one that meets terrain digs in and grows into a little
## flower that shoots, for good. Pick them off in the air.

@export var shot: ProjectileDef
@export_range(0, 3000, 10, "suffix:px/s") var shot_speed: float = 300.0
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.4
@export_range(0, 20, 0.1, "suffix:s") var grows: float = 1.4
## It looks for somewhere to root after this long.
@export_range(0, 60, 0.5, "suffix:s") var roots_after: float = 3.5


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var solids: Solids = FoeKit.solids_of(e)
	if e.state.has("up"):  # planted
		e.vel = Vector2.ZERO
		e.state.k = minf(1.0, float(e.state.k) + delta / grows)
		if e.state.k < 1.0 or to.length() > 900.0 or e.confused():
			e.tell = 0.0
			return
		e.fire -= delta
		e.tell = clampf(1.0 - e.fire / 0.5, 0.0, 1.0)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.fire = every
			e.shoot(shot, to.normalized() * shot_speed, (e.state.up as Vector2) * e.def.radius * 2.6)
		return
	Motions.jitter(e, 2600.0, delta)
	Motions.separate(e, combat.enemies, 60.0, 900.0, delta)
	if e.clock > roots_after + 10.0 or float(e.state.get("t", 0.0)) > roots_after:
		var edge: Dictionary = solids.nearest_edge(e.position, 700.0) if solids != null else {}
		if not edge.is_empty():
			to = (solids.edge_point(edge).point as Vector2) - e.position
	e.state.t = float(e.state.get("t", 0.0)) + delta
	Motions.seek(e, to, speed, 4.0, delta)
	Motions.cap(e, speed, 1.0)
	if solids != null and float(e.state.t) > 0.8:
		var near: Dictionary = solids.nearest_edge(e.position, e.def.radius + 10.0)
		if not near.is_empty():
			var at: Dictionary = solids.edge_point(near)
			e.state.up = at.normal
			e.position = (at.point as Vector2) + (at.normal as Vector2) * e.def.radius
			e.state.k = 0.0
			e.fire = every


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	if e.state.has("up"):
		var up: Vector2 = e.state.up
		var k: float = ease(float(e.state.k), 0.5)
		var head: Vector2 = up * r * 2.6 * k + up.orthogonal() * sin(t * 2.0) * 5.0 * k
		FoeArt.stem(e, -up * r, head, 5.0, 4.0, 3.0)
		for s: float in [-1.0, 1.0]:
			FoeArt.leaf(e, -up * r * 0.6, up.angle() + s * 1.1, r * 1.9 * k, r * 0.8 * k, FoeArt.LEAF)
		for i: int in 7:
			FoeArt.leaf(e, head, TAU * i / 7.0 + t * 0.4, r * 1.25 * k, r * 0.8 * k, FoeKit.blink(Color("#ff8fc7"), e.tell))
		FoeKit.disc(e, head, r * 0.6, Color("#ffd447"), 3.0)
		FoeKit.eye(e, head, r * 0.35, Combat.current.player.position - e.position)
		return true
	for i: int in 3:
		var a: float = t * 22.0 + TAU * i / 3.0
		FoeArt.leaf(e, Vector2(0, -r * 1.1), PI if cos(a) < 0.0 else 0.0, r * 1.7 * absf(cos(a)) + 2.5, r * 0.5, FoeArt.LEAF)
	FoeKit.poly(e, [Vector2(0, -1.1) * r, Vector2(0.8, -0.3) * r, Vector2(0.6, 0.6) * r, Vector2(0, 1.35) * r, Vector2(-0.6, 0.6) * r, Vector2(-0.8, -0.3) * r], col, 3.0)
	FoeKit.eye(e, Vector2(0, -r * 0.1), r * 0.4, Combat.current.player.position - e.position, FoeKit.INK)
	return true
