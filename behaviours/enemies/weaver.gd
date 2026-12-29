@tool
class_name WeaverBrain
extends EnemyBrain
## A spider hanging in the air. It throws out spindles round where you are; threads draw tight between
## them. Inside the shape you're slowed, and if you're still there when they snap shut you're cut and a web
## sticks to you: that slows you too, and webs stack. Killing it drops the web (not one that's on you).

@export_range(0, 2000, 10, "suffix:px") var keep: float = 440.0
@export_group("Web")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 3.0
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.5
@export_range(3, 8, 1) var spindles: int = 3
## How far from you they land.
@export_range(0, 1000, 5, "suffix:px") var size: float = 250.0
@export_range(0.05, 5, 0.05, "suffix:s") var flight: float = 0.45
## From landing to the cut.
@export_range(0, 5, 0.05, "suffix:s") var tighten: float = 1.0
@export_range(0, 5, 0.05, "suffix:s") var cut: float = 0.25
## A web that caught you stays on you this long.
@export_range(0, 20, 0.1, "suffix:s") var sticks: float = 3.5


func draw_reach() -> float:
	return 1300.0


## Is a circle at p (radius r) inside the shape, or on its edge?
static func caught(web: PackedVector2Array, p: Vector2, r: float) -> bool:
	if Geometry2D.is_point_in_polygon(p, web):
		return true
	for i: int in web.size():
		if Geometry2D.get_closest_point_to_segment(p, web[i], web[(i + 1) % web.size()]).distance_to(p) < r:
			return true
	return false


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight and not e.confused()
	e.aim = to.normalized()
	if e.state.has("web"):
		_web(e, combat, delta)
	elif near or e.tell > 0.0:
		e.fire -= delta
		if e.fire < wind_up:
			e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		if e.fire <= 0.0:
			e.tell = 0.0
			e.fire = every
			_throw(e, combat)
	else:
		e.fire = maxf(e.fire, wind_up)
	if near:
		Motions.keep_distance(e, to, keep, speed, 2.5, 1.0, delta)
	else:
		Motions.go_home(e, speed, 2.0, delta)
	e.vel += Vector2(0, cos(e.clock * 2.2)) * 60.0 * delta
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _throw(e: Enemy, combat: Combat) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	var mid: Vector2 = combat.player.position + combat.player.velocity * 0.25
	var turn: float = randf() * TAU
	var web: PackedVector2Array = []
	for i: int in spindles:
		var dir: Vector2 = Vector2.from_angle(turn + TAU * i / spindles)
		web.append(mid + dir * maxf(40.0, FoeKit.beam_length(solids, mid, dir, size) - 8.0))
	e.state.web = web
	e.state.from = e.position
	e.state.web_t = 0.0
	Sfx.play(&"enemy_shot", e.position)


func _web(e: Enemy, combat: Combat, delta: float) -> void:
	var was: float = e.state.web_t
	e.state.web_t = was + delta
	var due: float = flight + tighten
	var web: PackedVector2Array = e.state.web
	if e.state.web_t >= flight and e.state.web_t < due and caught(web, combat.player.position, 0.0):
		combat.player.webs.hold(e.get_instance_id(), 0.12)
	if was < due and e.state.web_t >= due:
		for p: Vector2 in web:
			combat.fx.sparks(p, e.def.color, 4, 1.0)
		combat.add_shake(4.0)
		Sfx.play(&"ice_shatter", web[0])
		if caught(web, combat.player.position, combat.player.radius() * 0.5):
			var mid: Vector2 = Vector2.ZERO
			for p: Vector2 in web:
				mid += p / web.size()
			combat.player.webs.add(sticks)
			combat.hurt_player((combat.player.position - mid).normalized())
	if e.state.web_t >= due + cut:
		e.state.erase("web")


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	if e.state.has("web"):
		_draw_web(e, t)
	var hot: Color = FoeKit.blink(col, e.tell)
	for s: float in [-1.0, 1.0]:  # legs, plucking
		for i: int in 4:
			var a: float = -0.9 + i * 0.55 + sin(t * 3.0 + i * 1.3 + s) * 0.1 - e.tell * 0.35
			var knee: Vector2 = Vector2(s * cos(a), sin(a)) * r * 1.5
			var foot: Vector2 = knee + Vector2(s * r * 0.45, r * (0.75 - e.tell * 0.6))
			e.draw_polyline([Vector2(s * r * 0.5, 0), knee, foot], FoeKit.INK, 7.0)
			e.draw_polyline([Vector2(s * r * 0.5, 0), knee, foot], col.darkened(0.3), 3.0)
	var belly: PackedVector2Array = []
	for i: int in 12:
		var a: float = TAU * i / 12.0
		belly.append(Vector2(cos(a) * r * 0.85, sin(a) * r * 1.05 - r * 0.35))
	FoeKit.poly(e, belly, hot, 4.0)
	FoeKit.poly(e, [Vector2(0, -r * 1.1), Vector2(r * 0.28, -r * 0.65), Vector2(0, -r * 0.2), Vector2(-r * 0.28, -r * 0.65)], FoeKit.CREAM, 3.0)
	FoeKit.disc(e, Vector2(0, r * 0.5), r * 0.52, hot.darkened(0.15), 4.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.eye(e, Vector2(s * r * 0.22, r * 0.5), r * 0.2, e.aim)
		e.draw_circle(Vector2(s * r * 0.36, r * 0.24), r * 0.07, FoeKit.CREAM)
	return true


func _draw_web(e: Enemy, t: float) -> void:
	var at: float = e.state.web_t
	var out: float = clampf(at / flight, 0.0, 1.0)
	var k: float = clampf((at - flight) / tighten, 0.0, 1.0)
	var pts: PackedVector2Array = []
	for p: Vector2 in e.state.web:
		pts.append((e.state.from as Vector2).lerp(p, ease(out, 0.4)) - e.position)
	if at >= flight + tighten:  # the cut
		var gone: float = clampf((at - flight - tighten) / maxf(cut, 0.01), 0.0, 1.0)
		e.draw_colored_polygon(pts, Color(1, 1, 1, 0.85 * (1.0 - gone)))
	elif out >= 1.0:
		e.draw_colored_polygon(pts, Color(e.def.color, 0.05 + 0.2 * k * k))
	for i: int in pts.size():
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % pts.size()]
		var side: Vector2 = (b - a).orthogonal().normalized()
		var slack: float = (1.0 - k) * 26.0
		var line: PackedVector2Array = []
		for j: int in 9:  # slack at first, humming as it draws tight
			var u: float = j / 8.0
			line.append(a.lerp(b, u) + side * sin(u * PI) * (slack * sin(t * 6.0 + i) + 3.0 * k * sin(t * 70.0)))
		e.draw_polyline(line, FoeKit.INK, 6.0 + 3.0 * k)
		e.draw_polyline(line, Color(e.def.color).lerp(Color.WHITE, k), 2.0 + 2.5 * k)
	for p: Vector2 in pts:
		var turn: Vector2 = Vector2.from_angle(t * 7.0) * 15.0
		FoeKit.poly(e, [p + turn, p + turn.orthogonal() * 0.5, p - turn, p - turn.orthogonal() * 0.5], FoeKit.CREAM, 3.0)
