@tool
class_name HeartStormOrganBrain
extends HeartBrain
## The Storm Organ: a ball of lightning wanders round it. Let it shock you, and you're charged for a while: get to
## a dead coil and punch it to pass the charge on. Hold it too long and it goes off in you. Every few
## seconds the organ breathes out, and everything is thrown away from it.

@export_range(1, 8, 1) var coils: int = 3
@export_range(100, 1500, 10, "suffix:px") var far: float = 740.0
@export_range(0.5, 30, 0.5, "suffix:s") var charged_time: float = 8.0
@export_range(5, 200, 1, "suffix:px") var ball_radius: float = 44.0
@export_range(0.5, 20, 0.1, "suffix:s") var breath_every: float = 3.6

const ZAP: Color = Color("#fff27a")


func raise(h: Heart, _combat: Combat) -> void:
	h.need = coils + h.round_
	h.state.charged = 0.0
	h.state.back = 0.0
	h.state.breath = -1
	h.state.lit = []
	h.state.coils = []
	h.state.from = randf() * TAU
	var spots: PackedVector2Array = []
	for i: int in h.need:
		var p: Vector2 = h.around(float(h.state.from) + TAU * i / h.need, far)
		spots.append(p)
		h.state.lit.append(false)
		h.piece(p, 52.0, INF, _hit.bind(h, i))
	h.state.spots = spots


func ball(h: Heart) -> Vector2:
	var a: float = float(h.state.from) + 0.8 + h.age * (0.42 + 0.08 * h.round_)
	return h.around(a, shell_at(0) + 175.0 + 90.0 * sin(h.age * 1.1), ball_radius)


func shield(h: Heart, combat: Combat, delta: float) -> void:
	var breath: int = floori(h.age / breath_every)
	if breath != int(h.state.breath):
		h.state.breath = breath
		if breath % 2 == 1:
			h.area.shift(Vector2.ZERO, -1.7)
			combat.fx.ring(h.position, h.def.radius * 1.5, shot_color)
		else:
			h.area.shift(Vector2(0, 0.45), 0.35)
	var p: Player = combat.player
	h.state.back = maxf(0.0, float(h.state.back) - delta)
	if h.state.charged > 0.0:
		h.state.charged -= delta
		if h.state.charged <= 0.0:  # too long
			h.state.charged = 0.0
			h.state.back = 1.0
			combat.fx.ring(p.position, 150.0, ZAP)
			combat.fx.sparks(p.position, ZAP, 24, 2.0)
			combat.hurt_player(Vector2.UP, 1.0)
			Sfx.play(&"ice_shatter", p.position, 1.5)
	elif h.state.back <= 0.0 and p.position.distance_to(ball(h)) < ball_radius + p.radius() + 8.0:
		charge(h, combat)


## The ball has shocked you.
func charge(h: Heart, combat: Combat) -> void:
	h.state.charged = charged_time
	combat.fx.sparks(combat.player.position, ZAP, 20, 1.8)
	combat.fx.ring(combat.player.position, 90.0, ZAP)
	combat.add_shake(6.0)
	Sfx.play(&"tear", combat.player.position, 1.7)


func _hit(part: EnemyPart, _dmg: float, _n: Vector2, source: HitSource, _status: bool, h: Heart, i: int) -> float:
	if source == null or not source.breaks_shields or h.state.lit[i] or h.phase != Heart.Phase.SHIELD:
		return 0.0
	var combat: Combat = Combat.current
	if h.state.charged <= 0.0:  # a dull clunk
		combat.fx.sparks(part.position, FoeKit.DIRT, 4, 0.6)
		Sfx.play(&"block", part.position)
		return 0.0
	h.state.lit[i] = true
	h.state.charged = 0.0
	h.state.back = 0.7
	_bolt(combat, combat.player.position, part.position)
	_bolt(combat, part.position, h.position)
	h.bump(part.position, ZAP)
	return 0.0


static func _bolt(combat: Combat, a: Vector2, b: Vector2) -> void:
	combat.zones.add({ "kind": &"bolt", "pts": PackedVector2Array([a, b]), "life": 0.35, "color": ZAP, "seed": randf() * 100.0 })


## With a charge: the dead coils. Without: the ball.
func targets(h: Heart) -> PackedVector2Array:
	var out: PackedVector2Array = []
	if not h.state.has("spots"):
		return out
	if h.state.charged <= 0.0:
		return [ball(h)]
	for i: int in h.need:
		if not h.state.lit[i]:
			out.append(h.state.spots[i])
	return out


func _zigzag(h: Heart, a: Vector2, b: Vector2, wild: float, width: float, t: float) -> void:
	var pts: PackedVector2Array = [a]
	var n: int = clampi(int(a.distance_to(b) / 40.0), 3, 24)
	var side: Vector2 = (b - a).normalized().orthogonal()
	var step: int = int(t * 18.0)
	for i: int in range(1, n):
		pts.append(a.lerp(b, float(i) / n) + side * wild * (fposmod(sin(i * 12.9898 + step * 78.233) * 43758.5, 2.0) - 1.0))
	pts.append(b)
	h.draw_polyline(pts, FoeKit.INK, width + 6.0)
	h.draw_polyline(pts, ZAP, width)


func draw_way(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD:
		return
	for i: int in h.need:
		var p: Vector2 = (h.state.spots as PackedVector2Array)[i] - h.position
		var lit: bool = h.state.lit[i]
		var ready: bool = not lit and h.state.charged > 0.0
		if lit:
			_zigzag(h, p, p.normalized() * h.def.radius, 24.0, 5.0, t + i)
		var out: Vector2 = p.normalized()
		var side: Vector2 = out.orthogonal()
		FoeKit.poly(h, [p + out * 70.0 - side * 44.0, p + out * 70.0 + side * 44.0, p + out * 40.0 + side * 24.0, p + out * 40.0 - side * 24.0], plate_color, 5.0)
		h.draw_line(p + out * 46.0, p - out * 10.0, FoeKit.INK, 34.0)
		h.draw_line(p + out * 46.0, p - out * 10.0, Color("#b87a4a") if not lit else Color("#ffb46a"), 24.0)
		for k: int in 4:
			var q: Vector2 = p + out * (40.0 - k * 13.0)
			h.draw_line(q - side * 19.0, q + side * 19.0, FoeKit.INK, 4.0)
		FoeKit.disc(h, p - out * 22.0, 28.0, ZAP if lit else (FoeKit.CREAM if ready and fmod(t * 5.0, 1.0) < 0.5 else plate_color.lightened(0.2)), 6.0)
		if ready:
			h.draw_arc(p, 78.0 + 8.0 * sin(t * 9.0), 0.0, TAU, 32, ZAP, 5.0)


func draw_over(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD or not h.state.has("spots"):
		return
	if h.state.charged <= 0.0:
		if h.state.back <= 0.0:
			var b: Vector2 = ball(h) - h.position
			h.draw_circle(b, ball_radius * 1.5, Color(ZAP, 0.2))
			for i: int in 5:
				_zigzag(h, b, b + Vector2.from_angle(t * 3.0 + i * 1.3) * ball_radius * 1.4, 9.0, 3.0, t + i * 3.0)
			FoeKit.disc(h, b, ball_radius * (0.7 + 0.06 * sin(t * 30.0)), ZAP, 5.0)
			h.draw_circle(b, ball_radius * 0.4, Color.WHITE)
		return
	var p: Vector2 = Combat.current.player.position - h.position  # you, charged: how long you have
	for i: int in 3:
		_zigzag(h, p + Vector2.from_angle(t * 5.0 + i * 2.1) * 16.0, p + Vector2.from_angle(t * 5.0 + i * 2.1 + 0.8) * 46.0, 8.0, 3.0, t + i)
	var k: float = float(h.state.charged) / charged_time
	h.draw_arc(p, 58.0, -PI / 2.0, -PI / 2.0 + TAU * k, 40, FoeKit.INK, 11.0)
	h.draw_arc(p, 58.0, -PI / 2.0, -PI / 2.0 + TAU * k, 40, ZAP if k > 0.3 or fmod(t * 8.0, 1.0) < 0.5 else Color("#ff4a5c"), 6.0)


func draw_mark(h: Heart, r: float, _t: float) -> void:
	FoeKit.poly(h, [Vector2(0.12, -0.5) * r, Vector2(-0.3, 0.08) * r, Vector2(-0.04, 0.08) * r, Vector2(-0.14, 0.52) * r, Vector2(0.3, -0.1) * r, Vector2(0.04, -0.1) * r], ZAP, 6.0)
