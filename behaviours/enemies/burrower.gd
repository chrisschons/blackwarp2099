@tool
class_name BurrowerBrain
extends EnemyBrain
## A worm that lives in the terrain. Nothing reaches it down there. It moves under the surface near
## you, the ground shaking where it will come up, bursts out in an arc over you and dives back in.

@export_range(1, 20, 1) var segments: int = 7
@export_range(0, 3, 0.05) var spacing: float = 1.1
@export_range(0, 10, 0.1, "suffix:s") var under: float = 1.6
@export_range(0, 5, 0.05, "suffix:s") var warn: float = 0.9
@export_range(0, 3000, 10, "suffix:px/s") var leap: float = 860.0
@export_range(0, 3000, 10, "suffix:px/s²") var fall: float = 900.0
@export var shot: ProjectileDef
@export_range(0, 30, 1) var spray: int = 5


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return 600.0


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return dmg if e.state.get("mode", &"") == &"out" else 0.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	var r: float = e.def.radius
	e.state.t = float(e.state.get("t", under * randf())) - delta
	e.tell = 0.0
	match e.state.get("mode", &"under"):
		&"under":
			_bury(e)
			if e.state.has("normal") and randf() < delta * 1.5:  # now and then: it's about here
				combat.fx.play(EffectDef.find(&"dust-puff"), { "at": e.position, "dir": e.state.normal, "power": 0.4 })
			if e.state.t <= 0.0:
				e.state.t = 0.5  # (nowhere to come up: tries again in a moment)
				if not e.confused() and _pick(e, combat, solids):
					e.state.mode = &"warn"
					e.state.t = warn
		&"warn":
			e.tell = 1.0 - maxf(0.0, e.state.t) / warn
			_bury(e)
			if randf() < delta * 7.0:
				combat.fx.play(EffectDef.find(&"dust-puff"), { "at": e.position, "dir": e.state.normal, "power": 0.5 + e.tell })
			if e.state.t <= 0.0:
				var to: Vector2 = combat.player.position - e.position
				var way: Vector2 = (to.normalized() + (e.state.normal as Vector2) * 0.8).normalized()
				e.vel = way * leap
				e.state.mode = &"out"
				e.state.t = 3.5
				e.state.air = 0.0
				FoeKit.grow_body(e, segments, 1.0, way, r * 0.92, r * 0.5)
				FoeKit.fan(e, shot, spray, 1.8, 260.0, e.state.normal, (e.state.normal as Vector2) * r)
				combat.terrain_hit(e.position, 60.0, 2.0, false, 10)
				combat.fx.play(EffectDef.find(&"debris"), { "at": e.position, "dir": e.state.normal })
				combat.add_shake(5.0)
				Sfx.play(&"heavy_shockwave", e.position)
		&"out":
			e.state.air += delta
			e.vel.y += fall * delta
			e.position += e.vel * delta
			FoeKit.follow(e, r * spacing)
			FoeKit.keep_in(e, 0.0)
			if e.state.air > 0.35 and solids.has_point_fast(e.position) or e.state.t <= 0.0:
				if not e.state.get("dive", false):
					e.state.dive = true
					e.state.t = minf(e.state.t, r * spacing * segments / maxf(200.0, e.vel.length()))
					combat.fx.play(EffectDef.find(&"dust-cloud"), { "at": e.position, "dir": Vector2.UP })
				elif e.state.t <= 0.0:  # all of it is in
					e.state.dive = false
					e.state.mode = &"under"
					e.home = e.position
					e.state.t = under * randf_range(0.7, 1.3)


## Out of reach: no body parts, and it doesn't hurt.
func _bury(e: Enemy) -> void:
	e.parts = []
	e.part_radius = []
	e.vel = Vector2.ZERO


## Where it comes up: the terrain nearest a point beside you.
func _pick(e: Enemy, combat: Combat, solids: Solids) -> bool:
	var p: Vector2 = combat.player.position
	if e.home.distance_to(p) > sight:
		return false
	var side: float = 1.0 if randf() < 0.5 else -1.0
	var edge: Dictionary = solids.nearest_edge(p + Vector2(side * randf_range(180.0, 340.0), 160.0), 700.0)
	if edge.is_empty():
		return false
	var q: Dictionary = solids.edge_point(edge)
	var room: Area = Area.current(e)
	if room != null and not Rect2(Vector2.ZERO, room.size).grow(-20.0).has_point(q.point):
		return false  # (the outside of a wall)
	e.position = q.point
	e.state.normal = q.normal
	return true


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	match e.state.get("mode", &"under"):
		&"under":
			return true
		&"warn":  # the ground breaking open
			var n: Vector2 = e.state.normal
			var side: Vector2 = n.orthogonal()
			for i: int in 7:
				var x: float = (i - 3) * r * 0.5
				var up: float = (1.0 - absf(x) / (r * 2.0)) * r * (0.3 + e.tell) * (0.7 + 0.3 * sin(t * 40.0 + i * 2.0))
				FoeKit.poly(e, [side * (x - r * 0.3), side * x + n * up, side * (x + r * 0.3)], e.def.color.darkened(0.4))
			e.draw_line(Vector2.ZERO, n * 150.0, Color(e.def.color, 0.5 * e.tell), 6.0)
			return true
	var solids: Solids = FoeKit.solids_of(e)
	for i: int in range(e.parts.size() - 1, -1, -1):
		if solids != null and solids.has_point_fast(e.parts[i]):
			continue
		FoeKit.disc(e, e.parts[i] - e.position, e.part_radius[i], col if i % 2 == 0 else col.darkened(0.3), 3.0)
	if solids != null and solids.has_point_fast(e.position):
		return true
	e.draw_set_transform(Vector2.ZERO, e.vel.angle())
	for i: int in 3:  # three teeth round a mouth
		var y: float = (i - 1) * r * 0.75
		FoeKit.poly(e, [Vector2(r * 0.2, y - r * 0.4), Vector2(r * 1.6, y * 0.4 + sin(t * 30.0) * 3.0), Vector2(r * 0.2, y + r * 0.4)], FoeKit.CREAM, 3.0)
	FoeKit.disc(e, Vector2.ZERO, r, col, 3.0)
	e.draw_arc(Vector2.ZERO, r * 0.65, -1.2, 1.2, 10, FoeKit.INK, 5.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
