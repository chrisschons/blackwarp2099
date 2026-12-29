@tool
class_name TollerBrain
extends EnemyBrain
## A big bell in a shield all round. It drifts in, swings back, and tolls: a wave spreads from it in a
## circle, with gaps to fly through (cracks of light show where, while it swings). Terrain stops the
## wave. A Beast attack breaks the shield.

@export_range(0, 5, 0.1, "suffix:s") var stun: float = 1.8
@export_range(0, 1000, 10, "suffix:px") var keep: float = 260.0
@export_group("Toll")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 3.6
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 1.2
@export_range(0, 2000, 10, "suffix:px") var reach: float = 560.0
@export_range(10, 2000, 10, "suffix:px/s") var wave_speed: float = 330.0
@export_range(1, 200, 1, "suffix:px") var width: float = 26.0
@export_range(1, 6, 1) var gaps: int = 2
## How wide each gap is.
@export_range(0, 3, 0.05, "suffix:rad") var gap: float = 0.85
const RAYS: int = 48


func guard(e: Enemy, dmg: float, n: Vector2, source: HitSource, _status: bool) -> float:
	return FoeKit.shielded(e, dmg, n, source, stun)


func draw_reach() -> float:
	return reach


## Is direction `a` in one of `count` gaps, the first about `first`?
static func in_gap(a: float, first: float, count: int, wide: float) -> bool:
	for i: int in count:
		if absf(angle_difference(a, first + TAU * i / count)) < wide * 0.5:
			return true
	return false


func think(e: Enemy, combat: Combat, delta: float) -> void:
	_waves(e, combat, delta)
	if FoeKit.stunned(e, delta):
		Motions.brake(e, 6.0, delta)
		e.tell = 0.0
		e.fire = wind_up + 0.6
		return
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight and not e.confused()
	if not near and e.tell <= 0.0:
		Motions.go_home(e, speed, 2.0, delta)
		Motions.cap(e, speed, 1.0)
		e.fire = maxf(e.fire, wind_up + 0.3)
		return
	e.fire -= delta
	if e.fire < wind_up:
		if e.tell <= 0.0:  # a gap to one side of you: near enough to reach, but you have to move
			e.state.gap = to.angle() + (0.8 if randf() < 0.5 else -0.8)
		Motions.brake(e, 5.0, delta)
		e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
		if e.fire <= 0.0:
			_toll(e, combat)
		return
	Motions.keep_distance(e, to, keep, speed, 3.0, 0.5, delta)
	Motions.separate(e, combat.enemies, e.def.radius * 5.0, 700.0, delta)
	Motions.cap(e, speed, 1.0)


func _toll(e: Enemy, combat: Combat) -> void:
	e.tell = 0.0
	e.fire = every
	e.state.swing = 1.0
	var solids: Solids = FoeKit.solids_of(e)
	var lens: PackedFloat32Array = []  # how far it gets each way before terrain
	for i: int in RAYS:
		lens.append(FoeKit.beam_length(solids, e.position, Vector2.from_angle(TAU * i / RAYS), reach))
	var list: Array = e.state.get("waves", [])
	list.append({ "at": e.position, "r": e.def.radius, "gap": e.state.gap, "lens": lens, "hit": false })
	e.state.waves = list
	combat.fx.ring(e.position, e.def.radius * 2.0, e.def.color)
	combat.add_shake(4.0)
	Sfx.play(&"beast_shockwave", e.position)


func _waves(e: Enemy, combat: Combat, delta: float) -> void:
	e.state.swing = float(e.state.get("swing", 0.0)) * exp(-delta * 2.2)
	var list: Array = e.state.get("waves", [])
	for i: int in range(list.size() - 1, -1, -1):
		var w: Dictionary = list[i]
		w.r += wave_speed * delta
		if w.r >= reach:
			list.remove_at(i)
			continue
		var to: Vector2 = combat.player.position - (w.at as Vector2)
		if w.hit or absf(to.length() - w.r) > width * 0.5 + combat.player.radius() or in_gap(to.angle(), w.gap, gaps, gap):
			continue
		if (w.lens as PackedFloat32Array)[posmod(roundi(to.angle() / TAU * RAYS), RAYS)] < w.r:
			continue  # behind terrain
		w.hit = true
		combat.hurt_player(to.normalized())


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for w: Dictionary in e.state.get("waves", []):
		_draw_wave(e, w)
	if e.tell > 0.0:  # light through the cracks where the gaps will be
		for i: int in gaps:
			var a: float = float(e.state.get("gap", 0.0)) + TAU * i / gaps
			var far: float = r * (2.0 + 2.6 * e.tell)
			e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(a - gap * 0.5) * far, Vector2.from_angle(a + gap * 0.5) * far], Color(FoeKit.CREAM, 0.1 + 0.25 * e.tell))
	var lean: float = sin(t * 9.0) * 0.45 * float(e.state.get("swing", 0.0)) + 0.5 * e.tell * signf(e.aim.x + 0.01)
	e.draw_set_transform(Vector2(0, -r * 0.9), lean)
	e.draw_circle(Vector2(sin(t * 9.0 + 1.0) * r * 0.2, r * 1.75), r * 0.24, FoeKit.INK)  # the clapper
	FoeKit.poly(e, [Vector2(-r * 0.3, 0), Vector2(r * 0.3, 0), Vector2(r * 0.62, r * 0.5), Vector2(r * 0.72, r * 1.2), Vector2(r * 1.02, r * 1.65),
		Vector2(-r * 1.02, r * 1.65), Vector2(-r * 0.72, r * 1.2), Vector2(-r * 0.62, r * 0.5)], FoeKit.blink(col, e.tell), 4.0)
	e.draw_line(Vector2(-r * 0.78, r * 1.32), Vector2(r * 0.78, r * 1.32), FoeKit.INK, 4.0)
	e.draw_line(Vector2(-r * 0.6, r * 0.45), Vector2(r * 0.6, r * 0.45), FoeKit.INK, 4.0)
	e.draw_arc(Vector2(0, -r * 0.12), r * 0.2, 0.0, TAU, 12, FoeKit.INK, 5.0)
	FoeKit.eye(e, Vector2(0, r * 0.88), r * 0.3, Vector2.DOWN if e.tell <= 0.0 else Vector2.ZERO)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.draw_bubble(e, r * 1.45, t)
	return true


## The wave, in as many pieces as terrain and its gaps leave.
func _draw_wave(e: Enemy, w: Dictionary) -> void:
	var at: Vector2 = (w.at as Vector2) - e.position
	var fade: float = clampf((reach - w.r) / 90.0, 0.0, 1.0)
	var piece: PackedVector2Array = []
	for i: int in RAYS + 1:
		var a: float = TAU * i / RAYS
		if in_gap(a, w.gap, gaps, gap) or (w.lens as PackedFloat32Array)[i % RAYS] < w.r:
			_draw_piece(e, piece, fade)
			piece = []
		else:
			piece.append(at + Vector2.from_angle(a) * w.r)
	_draw_piece(e, piece, fade)


func _draw_piece(e: Enemy, piece: PackedVector2Array, fade: float) -> void:
	if piece.size() < 2:
		return
	e.draw_polyline(piece, Color(FoeKit.INK, fade), width + 6.0)
	e.draw_polyline(piece, Color(e.def.color, fade), width)
	e.draw_polyline(piece, Color(1, 1, 1, fade), width * 0.35)
