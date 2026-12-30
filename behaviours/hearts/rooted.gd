@tool
class_name HeartRootedBrain
extends HeartBrain
## The Rooted Heart: cables feed it from the walls, and everything falls toward it. Each has a swollen knot that
## slides along it: shoot that till it snaps. Then the chamber's weight goes with it for a moment. The
## lumps of charge running down the cables burn.

@export_range(1, 8, 1) var cables: int = 3
@export_range(0.001, 1, 0.005) var knot_health: float = 0.06
@export_range(10, 200, 1, "suffix:px") var knot_radius: float = 40.0
## A lump of charge runs down each this often.
@export_range(0.2, 20, 0.1, "suffix:s") var pulse_every: float = 3.0
@export_range(50, 3000, 10, "suffix:px/s") var pulse_speed: float = 520.0


func raise(h: Heart, _combat: Combat) -> void:
	h.need = cables + h.round_
	var from: float = randf() * TAU
	var all: Array[Dictionary] = []
	for i: int in h.need:
		var a: float = from + TAU * (i + randf_range(-0.12, 0.12)) / h.need
		var c: Dictionary = { "a": a, "end": h.wall(a) - h.position, "seed": randf() * 10.0, "cut": -1.0, "at": 0.5 }
		c.knot = h.piece(h.position + point(h, c, 0.5), knot_radius, h.max_hp * knot_health, Callable(), _snap.bind(h, c))
		all.append(c)
	h.state.cables = all
	h.state.lurch = 0.0
	h.area.shift(Vector2.ZERO, 1.05)


## Where a share `k` of the way along the cable is (0: the heart, 1: the wall), from the heart.
func point(h: Heart, c: Dictionary, k: float) -> Vector2:
	var d: Vector2 = Vector2.from_angle(c.a)
	var from: Vector2 = d * h.def.radius * 0.92
	var bow: float = sin(PI * k)
	var side: float = sin(k * 7.0 + float(c.seed) + h.clock * 0.9) * 46.0 + sin(k * 3.0 - float(c.seed) * 2.0 + h.clock * 0.5) * 70.0
	return from.lerp(c.end, k) + d.orthogonal() * bow * side


func shield(h: Heart, combat: Combat, delta: float) -> void:
	if h.state.lurch > 0.0:
		h.state.lurch -= delta
		if h.state.lurch <= 0.0:
			h.area.shift(Vector2.ZERO, 1.05)
	for c: Dictionary in h.state.cables:
		if c.cut >= 0.0:
			c.cut += delta
			continue
		c.at = 0.5 + 0.24 * sin(h.age * (0.5 + 0.12 * h.round_) + float(c.seed))
		if Heart.whole(c.knot):
			(c.knot as EnemyPart).position = h.position + point(h, c, c.at)
		var k: float = pulse_at(h, c)
		if k >= 0.0:
			var q: Vector2 = h.position + point(h, c, k)
			if combat.player.position.distance_to(q) < 30.0 + combat.player.radius():
				combat.hurt_player((combat.player.position - q).normalized(), 1.0)


## Where its lump of charge is (−1: none on it).
func pulse_at(h: Heart, c: Dictionary) -> float:
	var run: float = maxf(200.0, (c.end as Vector2).length() - h.def.radius)
	var k: float = 1.0 - fposmod(h.age + float(c.seed), pulse_every) * pulse_speed / run
	return k if k >= 0.0 and h.age > 1.0 else -1.0


func _snap(part: EnemyPart, h: Heart, c: Dictionary) -> void:
	if not is_instance_valid(h) or h.phase != Heart.Phase.SHIELD:
		return
	c.cut = 0.0
	h.bump(part.position, shot_color)
	Combat.current.fx.ink(part.position, Vector2.UP, shot_color, 24, 2.0)
	h.state.lurch = 1.8
	h.area.shift(Vector2.from_angle(c.a) * 1.9)
	for i: int in 3:
		h.junk.put(part.position, randf_range(12, 24), Vector2.from_angle(randf() * TAU) * 380.0)


func _length(h: Heart, c: Dictionary, a: float, b: float, col: Color, r0: float, r1: float) -> void:
	var pts: PackedVector2Array = []
	for i: int in 19:
		pts.append(point(h, c, lerpf(a, b, i / 18.0)))
	FoeKit.limb(h, pts, r0, r1, col, 6.0)


func draw_way(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD:
		return
	var col: Color = plate_color.lerp(shot_color, 0.28)
	for c: Dictionary in h.state.get("cables", []):
		var gone: float = clampf(float(c.cut) / 0.9, 0.0, 1.0)
		if c.cut >= 0.0:  # both ends whip back
			if gone < 1.0:
				_length(h, c, 0.0, maxf(0.02, float(c.at) * (1.0 - gone)), col, 21.0, 8.0)
			_length(h, c, 1.0, lerpf(c.at, 0.93, gone), col, 27.0, 8.0)
			continue
		_length(h, c, 0.0, 1.0, col, 19.0, 28.0)
		for i: int in 12:  # ribs
			var k: float = (i + 0.5) / 12.0
			var p: Vector2 = point(h, c, k)
			var n: Vector2 = (point(h, c, k + 0.01) - p).normalized().orthogonal() * lerpf(17.0, 26.0, k)
			h.draw_line(p - n, p + n, col.darkened(0.4), 5.0)
		var pulse: float = pulse_at(h, c)
		if pulse >= 0.0:
			var q: Vector2 = point(h, c, pulse)
			h.draw_circle(q, 46.0, Color(shot_color, 0.25))
			FoeKit.disc(h, q, 32.0, shot_color, 6.0)
			h.draw_circle(q, 17.0, Color.WHITE)
		if Heart.whole(c.knot):
			var part: EnemyPart = c.knot
			var q: Vector2 = part.position - h.position
			var hurt: float = 1.0 - part.hp / part.max_hp
			var r: float = knot_radius * (1.0 + 0.08 * sin(t * 6.0 + float(c.seed)) + 0.25 * hurt)
			h.draw_circle(q, r * 1.5, Color(Color("#ffe36a"), 0.18))
			FoeKit.disc(h, q, r, Color.WHITE if part.flash > 0.0 else Color("#ffe36a").lerp(Color("#ff4a5c"), hurt), 6.0)
			for i: int in 5:
				var d: Vector2 = Vector2.from_angle(i * 1.26 + float(c.seed))
				h.draw_line(q + d * r * 0.25, q + d * r * (0.45 + 0.5 * hurt), FoeKit.INK, 4.0)


func draw_mark(h: Heart, r: float, t: float) -> void:
	for i: int in 5:
		var d: Vector2 = Vector2.from_angle(i * TAU / 5.0 + 0.3)
		h.draw_line(d * r * 0.12, d.rotated(0.35 * sin(t + i)) * r * 0.5, FoeKit.INK, 11.0)
	FoeKit.disc(h, Vector2.ZERO, r * 0.2, Color("#ffe36a"), 5.0)
