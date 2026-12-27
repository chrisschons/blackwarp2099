@tool
class_name PhantomBrain
extends EnemyBrain
## Fades out and comes back somewhere else near you (a ghost of it shows where first), fires a cross
## of shots, then a turned one, and goes again. Nothing hits it while it's gone.

@export_range(0, 10, 0.1, "suffix:s") var stay: float = 2.0
@export_range(0, 5, 0.05, "suffix:s") var gone: float = 0.8
@export_range(0, 2000, 10, "suffix:px") var near_min: float = 220.0
@export_range(0, 2000, 10, "suffix:px") var near_max: float = 420.0
@export var shot: ProjectileDef
## Each cross: this many ways, this many shots deep.
@export_range(2, 12, 1) var ways: int = 4
@export_range(1, 6, 1) var deep: int = 3
@export_range(0, 1000, 10, "suffix:px/s") var shot_speed: float = 260.0


func moves_itself() -> bool:
	return true


func guard(e: Enemy, dmg: float, _n: Vector2, _source: HitSource, _status: bool) -> float:
	return 0.0 if float(e.state.get("gone", 0.0)) > 0.0 else dmg


func draw_reach() -> float:
	return near_max * 2.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	e.position.y += cos(e.clock * 2.5) * 12.0 * delta
	if float(e.state.get("gone", 0.0)) > 0.0:
		e.state.gone -= delta
		if e.state.gone <= 0.0:
			e.position = e.state.next
			e.state.t = 0.0
			e.state.shots = 0
			combat.fx.ring(e.position, e.def.radius * 2.0, e.def.color)
		return
	e.tell = 0.0
	if to.length() > sight * 1.6 or e.confused():
		return
	e.state.t = float(e.state.get("t", 0.0)) + delta
	var n: int = e.state.get("shots", 0)
	var due: float = stay * (0.35 if n == 0 else 0.7)
	if n < 2:
		e.tell = clampf(1.0 - (due - e.state.t) / (stay * 0.3), 0.0, 1.0)
		if e.state.t >= due:
			e.state.shots = n + 1
			e.tell = 0.0
			for k: int in deep:
				FoeKit.ring(e, shot, ways, shot_speed * (1.0 - 0.16 * k), PI / ways * n)
	if e.state.t >= stay:
		var solids: Solids = FoeKit.solids_of(e)
		var room: Area = Area.current(e)
		for i: int in 12:
			var at: Vector2 = combat.player.position + Vector2.from_angle(randf() * TAU) * randf_range(near_min, near_max)
			if room == null or (Rect2(Vector2.ZERO, room.size).grow(-60.0).has_point(at) and solids.push_out(at, e.def.radius * 1.5).distance_to(at) < 1.0):
				e.state.next = at
				e.state.gone = gone
				e.vel = Vector2.ZERO
				return
		e.state.t = stay * 0.5  # nowhere to go: a little later


func touched(e: Enemy) -> void:
	e.vel = Vector2.ZERO


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var left: float = e.state.get("gone", 0.0)
	if left > 0.0:
		var k: float = 1.0 - left / gone
		_ghost(e, Vector2.ZERO, col, t, maxf(0.0, 1.0 - k * 3.0), 1.0 + k)
		_ghost(e, (e.state.next as Vector2) - e.position, col, t, 0.15 + 0.5 * k, 1.6 - 0.6 * k)
		return true
	_ghost(e, Vector2.ZERO, FoeKit.blink(col, e.tell), t, 1.0, 1.0)
	return true


func _ghost(e: Enemy, at: Vector2, col: Color, t: float, alpha: float, big: float) -> void:
	if alpha <= 0.0:
		return
	var r: float = e.def.radius * big
	var ink: Color = Color(FoeKit.INK, alpha)
	var robe: PackedVector2Array = []
	for i: int in 9:
		robe.append(at + Vector2(cos(PI + PI * i / 8.0) * r, sin(PI + PI * i / 8.0) * r * 1.1))
	for i: int in 6:  # a ragged hem
		robe.append(at + Vector2(lerpf(r, -r, i / 5.0), r * (1.3 if i % 2 == 0 else 0.75) + sin(t * 6.0 + i) * r * 0.12))
	e.draw_colored_polygon(robe, Color(col, alpha))
	robe.append(robe[0])
	e.draw_polyline(robe, ink, 3.0)
	for s: float in [-1.0, 1.0]:
		e.draw_colored_polygon([at + Vector2(s * r * 0.15, -r * 0.15), at + Vector2(s * r * 0.65, -r * 0.45), at + Vector2(s * r * 0.55, r * 0.05)], ink)
