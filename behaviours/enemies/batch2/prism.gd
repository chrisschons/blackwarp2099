@tool
class_name PrismBrain
extends CycleBrain
## The Odd. A lump of glass that hangs still. Its beam bounces: off a wall, off the next, up to `bounces` times, and the line shows the whole way before it
## comes. Safe behind a rock isn't safe.

@export_range(0, 10, 1) var bounces: int = 3
@export_range(0, 5, 0.05, "suffix:s") var shines: float = 0.55
@export_range(1, 200, 1, "suffix:px") var width: float = 20.0
const COLORS: Array[Color] = [Color("#ff5f7e"), Color("#ffd447"), Color("#7dff9a"), Color("#7fe3ff"), Color("#c77dff")]


func draw_reach() -> float:
	return 2600.0


## The beam's corners from `at` along `dir`.
static func path(solids: Solids, at: Vector2, dir: Vector2, count: int, room: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = [at]
	for i: int in count + 1:
		var far: float = FoeKit.beam_length(solids, at, dir, 1500.0)
		var end: Vector2 = at + dir * far
		var n: Vector2 = Vector2.ZERO
		if room.size.x > 0.0 and not room.has_point(end):  # the room's edge is a mirror too
			var clip: PackedVector2Array = Geometry2D.intersect_polyline_with_polygon([at, end], [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)])[0] if not Geometry2D.intersect_polyline_with_polygon([at, end], [room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y)]).is_empty() else PackedVector2Array([at, at])
			end = clip[1]
			n = Vector2(-signf(dir.x), 0) if absf(end.x - room.position.x) < 2.0 or absf(end.x - room.end.x) < 2.0 else Vector2(0, -signf(dir.y))
		elif far < 1499.0 and solids != null:
			n = solids.normal_at(end, 60.0, -dir)
		out.append(end)
		if n == Vector2.ZERO:
			break
		dir = dir.bounce(n).normalized() if dir.dot(n) < 0.0 else dir
		at = end + n * 8.0
		if dir.dot(n) <= 0.0:
			break
	return out


func winding(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)
	if e.tell < 0.72:
		e.aim = to.normalized()
	var room: Area = Area.current(e)
	e.state.path = path(FoeKit.solids_of(e), e.position, e.aim, bounces, Rect2(Vector2.ZERO, room.size) if room != null else Rect2())


func begin(e: Enemy, combat: Combat, _to: Vector2) -> float:
	combat.add_shake(3.0)
	Sfx.play(&"release_full", e.position)
	return shines


func act(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	Motions.brake(e, 9.0, delta)
	var pts: PackedVector2Array = e.state.path
	for i: int in pts.size() - 1:
		if FoeKit.hurt_line(combat, pts[i], pts[i + 1], width * 0.5):
			return


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	if (e.tell > 0.0 or busy(e)) and e.state.has("path"):
		var pts: PackedVector2Array = []
		for p: Vector2 in e.state.path:
			pts.append(p - e.position)
		if pts.size() > 1 and busy(e):
			e.draw_polyline(pts, FoeKit.INK, width + 8.0)
			for i: int in pts.size() - 1:
				var side: Vector2 = (pts[i + 1] - pts[i]).orthogonal().normalized()
				for j: int in 5:
					e.draw_line(pts[i] + side * (j - 2) * width * 0.2, pts[i + 1] + side * (j - 2) * width * 0.2, COLORS[(j + i) % 5], width * 0.21)
				e.draw_circle(pts[i + 1], width * (0.8 + 0.2 * sin(t * 50.0)), Color.WHITE)
		elif pts.size() > 1:
			e.draw_polyline(pts, Color(1, 1, 1, 0.2 + 0.6 * e.tell), lerpf(10.0, 2.0, e.tell))
	var turn: float = 0.12 * sin(t * 1.4)
	var tri: PackedVector2Array = FoeArt.put([Vector2(0, -1.25), Vector2(1.1, 0.7), Vector2(-1.1, 0.7)], Vector2.ZERO, turn, r)
	FoeKit.poly(e, tri.duplicate(), FoeKit.blink(col, e.tell), 5.0)
	for i: int in 5:
		var u: float = (i + 0.5) / 5.0
		e.draw_line(tri[0].lerp(tri[1], 0.25 + 0.7 * u), tri[2].lerp(tri[1], u), Color(COLORS[i], 0.55 + 0.45 * e.tell), 6.0)
	FoeKit.poly(e, FoeArt.put([Vector2(0, -1.25), Vector2(0.3, -0.05), Vector2(-1.1, 0.7)], Vector2.ZERO, turn, r), Color(1, 1, 1, 0.35), 2.0)
	FoeKit.eye(e, Vector2(0, 0.12) * r, r * 0.36, Combat.current.player.position - e.position)
	return true
