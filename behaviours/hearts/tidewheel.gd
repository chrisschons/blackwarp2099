@tool
class_name HeartTidewheelBrain
extends HeartBrain
## The Tidewheel: plates to stand on till they're charged. They leak while you're off them, and the tide keeps
## turning: gravity drags you off one side, then the other.

@export_range(1, 8, 1) var plates: int = 3
@export_range(20, 400, 5, "suffix:px") var plate_radius: float = 118.0
@export_range(100, 1500, 10, "suffix:px") var far: float = 700.0
@export_range(0.2, 20, 0.1, "suffix:s") var charge_time: float = 3.4
## Share of a charge that leaks away a second.
@export_range(0, 1, 0.01) var leak: float = 0.07
@export_range(0.5, 20, 0.1, "suffix:s") var tide_every: float = 4.6
@export_range(0, 4, 0.05) var tide: float = 1.7


func raise(h: Heart, _combat: Combat) -> void:
	h.need = plates + (1 if h.round_ == 2 else 0)
	h.state.k = []
	h.state.turned = -1
	h.state.from = randf() * TAU
	for i: int in h.need:
		h.state.k.append(0.0)


## They sit still at first; later they drift round.
func at(h: Heart, i: int) -> Vector2:
	return h.around(float(h.state.from) + TAU * i / h.need + 0.075 * h.round_ * h.age, far, plate_radius * 0.6)


func shield(h: Heart, combat: Combat, delta: float) -> void:
	var turn: int = floori(h.age / tide_every)
	if turn != int(h.state.turned):
		h.state.turned = turn
		h.area.shift(Vector2(tide * (1.0 if turn % 2 == 0 else -1.0), 0.25 if h.round_ < 2 else 0.8 * sin(turn * 2.1)))
	for i: int in h.need:
		var k: float = h.state.k[i]
		if k >= 1.0:
			continue
		var p: Vector2 = at(h, i)
		var on: bool = combat.player.position.distance_to(p) < plate_radius
		k = k + delta / charge_time if on else maxf(0.0, k - leak * delta)
		if on and fmod(k * 8.0, 1.0) < delta / charge_time * 8.0:
			Sfx.play(&"mw_tap", Vector2.INF, 0.7 + 0.8 * k, -6.0)
		if k >= 1.0:
			h.state.k[i] = 1.0
			h.bump(p, shot_color)
		else:
			h.state.k[i] = k


func targets(h: Heart) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in h.state.get("k", []).size():
		if h.state.k[i] < 1.0:
			out.append(at(h, i))
	return out


func draw_way(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD:
		return
	for i: int in h.need:
		var p: Vector2 = at(h, i) - h.position
		var k: float = h.state.k[i]
		var full: bool = k >= 1.0
		if full:  # it draws the shield off
			var pts: PackedVector2Array = []
			for j: int in 13:
				pts.append(p.lerp(p.normalized() * h.def.radius, j / 12.0) + p.normalized().orthogonal() * sin(j * 1.4 - t * 11.0) * 13.0 * sin(PI * j / 12.0))
			h.draw_polyline(pts, FoeKit.INK, 15.0)
			h.draw_polyline(pts, shot_color, 8.0)
		h.draw_circle(p, plate_radius, Color(shot_color, 0.1 + 0.16 * k))
		h.draw_arc(p, plate_radius, 0.0, TAU, 48, FoeKit.INK, 13.0)
		h.draw_arc(p, plate_radius, 0.0, TAU, 48, plate_color.lightened(0.35), 7.0)
		if k > 0.0:
			h.draw_arc(p, plate_radius, -PI / 2.0, -PI / 2.0 + TAU * k, 48, Color.WHITE if full else shot_color, 9.0)
		for j: int in 6:  # paddles
			var d: Vector2 = Vector2.from_angle(t * (0.4 + 2.5 * k) + TAU * j / 6.0)
			h.draw_line(p + d * plate_radius * 0.35, p + d * plate_radius * 0.72, Color(shot_color, 0.35 + 0.6 * k), 8.0)
		h.draw_circle(p, plate_radius * 0.3 * maxf(0.25, k), Color(shot_color, 0.9))


func draw_mark(h: Heart, r: float, t: float) -> void:  # a water wheel
	for j: int in 8:
		var d: Vector2 = Vector2.from_angle(t * 0.9 + TAU * j / 8.0)
		h.draw_line(d * r * 0.1, d * r * 0.42, FoeKit.INK, 12.0)
		h.draw_line(d * r * 0.1, d * r * 0.4, shot_color, 6.0)
	h.draw_arc(Vector2.ZERO, r * 0.42, 0.0, TAU, 32, FoeKit.INK, 8.0)
	FoeKit.disc(h, Vector2.ZERO, r * 0.12, FoeKit.CREAM, 4.0)
