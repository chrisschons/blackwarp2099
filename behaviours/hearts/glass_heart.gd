@tool
class_name HeartGlassBrain
extends HeartBrain
## The Glass Heart: it burns you with a long beam. Block it (hold Beast, facing it) and it comes back off your
## guard: up or down tilts it, and it bends to a lens it nearly hits. Hold it on every lens till it bursts.

@export_range(1, 8, 1) var lenses: int = 3
## Seconds of beam to burst one.
@export_range(0.1, 10, 0.1, "suffix:s") var burst_time: float = 1.0
@export_range(0.1, 5, 0.1, "suffix:s") var aim_time: float = 1.1
@export_range(0.5, 20, 0.1, "suffix:s") var beam_time: float = 4.2
@export_range(0, 10, 0.1, "suffix:s") var beam_rest: float = 1.2
## How fast the beam comes round after you (radians a second).
@export_range(0, 5, 0.05) var beam_turn: float = 0.75
## It bends to a lens within this many radians.
@export_range(0, 1.5, 0.01) var bend: float = 0.42

const GLASS: Color = Color("#bff6ff")


func raise(h: Heart, combat: Combat) -> void:
	h.need = lenses + h.round_
	h.state.heat = []
	h.state.burst = []
	for i: int in h.need:
		h.state.heat.append(0.0)
		h.state.burst.append(false)
	h.state.beam = -aim_time - 0.8
	h.state.dir = (combat.player.position - h.position).angle()
	h.state.back = PackedVector2Array()
	h.area.shift(Vector2(0, 0.35))


func lens(h: Heart, i: int) -> Vector2:
	var a: float = h.age * 0.16 * (1.0 if h.round_ % 2 == 0 else -1.0) + TAU * i / h.need
	return h.position + Vector2.from_angle(a) * (shell_at(h.round_) + 165.0)


func targets(h: Heart) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i: int in h.state.get("burst", []).size():
		if not h.state.burst[i]:
			out.append(lens(h, i))
	return out


## Can someone facing `face` block a beam going along `dir`?
static func blocks(dir: Vector2, face: float) -> bool:
	return -dir.x * face > -0.35


## The way a beam along `dir` comes back off a guard facing `face`, tilted by `tilt` (−1 up to 1 down).
static func reflected(dir: Vector2, face: float, tilt: float) -> Vector2:
	var back: Vector2 = -dir if absf(dir.x) < 0.35 else dir.bounce(Vector2(face, 0.0))
	return back.normalized().rotated(tilt * 0.6 * face)


func shield(h: Heart, combat: Combat, delta: float) -> void:
	h.area.shift(Vector2.from_angle(PI / 2.0 + h.age * 0.25) * 0.4)
	var p: Player = combat.player
	var to: float = (p.position - h.position).angle()
	h.state.beam += delta
	h.state.back = PackedVector2Array()
	var on: float = h.state.beam
	if on < 0.0:
		h.state.dir = rotate_toward(h.state.dir, to, 2.6 * delta)
		h.tell = clampf(1.0 + on / aim_time, 0.001, 1.0)
		return
	h.tell = 0.0
	if on > beam_time:
		h.state.beam = -aim_time - beam_rest * (1.0 - 0.25 * h.round_)
		return
	h.state.dir = rotate_toward(h.state.dir, to, beam_turn * (1.0 + 0.2 * h.round_) * delta)
	var ab: PackedVector2Array = beam(h)
	var near: Vector2 = Geometry2D.get_closest_point_to_segment(p.position, ab[0], ab[1])
	if near.distance_to(p.position) > 24.0 + p.radius():
		return
	var dir: Vector2 = Vector2.from_angle(h.state.dir)
	if p.beast == null or not p.beast.blocking or not blocks(dir, p.face):
		FoeKit.hurt_line(combat, ab[0], ab[1], 14.0)
		return
	_send_back(h, combat, dir, delta)


func _send_back(h: Heart, combat: Combat, dir: Vector2, delta: float) -> void:
	var p: Player = combat.player
	var back: Vector2 = reflected(dir, p.face, Input.get_axis("move_up", "move_down"))
	var best: int = -1
	var off: float = bend
	for i: int in h.need:
		if h.state.burst[i]:
			continue
		var l: Vector2 = lens(h, i)
		var a: float = absf(back.angle_to(l - p.position))
		var clear: Vector2 = Geometry2D.get_closest_point_to_segment(h.position, p.position, l)
		if a < off and clear.distance_to(h.position) > shell_at(h.round_) * 0.95:
			off = a
			best = i
	var end: Vector2
	if best >= 0:
		end = lens(h, best)
		h.state.heat[best] += delta / burst_time
		combat.fx.sparks(end, GLASS, 1, 1.2)
		if h.state.heat[best] >= 1.0:
			h.state.burst[best] = true
			Sfx.play(&"ice_shatter", end, 1.3)
			h.bump(end, GLASS)
	else:
		end = p.position + back * FoeKit.beam_length(h.area.solids, p.position, back, 2400.0)
		var hits: float = Geometry2D.segment_intersects_circle(p.position, end, h.position, h.def.radius)
		if hits >= 0.0:
			end = p.position.lerp(end, hits)
			h.flare = maxf(h.flare, 0.5)
	h.state.back = PackedVector2Array([p.position + Vector2(p.face * 26.0, 0), end])
	p.move_and_collide(dir * 40.0 * delta)
	combat.fx.sparks(p.position + Vector2(p.face * 30.0, 0), GLASS, 1, 0.8)
	Sfx.play(&"reflect", p.position, 1.0, -8.0)


## [from, to]: it stops at a guard.
func beam(h: Heart) -> PackedVector2Array:
	var d: Vector2 = Vector2.from_angle(h.state.dir)
	var from: Vector2 = h.position + d * h.def.radius
	var to: Vector2 = from + d * FoeKit.beam_length(h.area.solids, from, d, 2600.0)
	return PackedVector2Array([from, to])


func draw_way(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD or not h.state.has("burst"):
		return
	for i: int in h.need:
		if h.state.burst[i]:
			continue
		var p: Vector2 = lens(h, i) - h.position
		var heat: float = clampf(h.state.heat[i], 0.0, 1.0)
		var out: Vector2 = p.normalized()
		var side: Vector2 = out.orthogonal()
		var c: Color = GLASS.lerp(Color("#ff7a4a"), heat)
		h.draw_circle(p, 70.0, Color(c, 0.14 + 0.2 * heat))
		h.draw_line(p.normalized() * h.def.radius, p - out * 30.0, FoeKit.INK, 14.0)
		h.draw_line(p.normalized() * h.def.radius, p - out * 30.0, plate_color.lightened(0.3), 7.0)
		var q: Vector2 = p + side * sin(t * 50.0) * 5.0 * heat
		FoeKit.poly(h, [q + out * 34.0, q + side * 52.0, q - out * 34.0, q - side * 52.0], c, 6.0)
		h.draw_colored_polygon([q + out * 18.0, q + side * 30.0, q], Color(1, 1, 1, 0.7))
		h.draw_arc(p, 66.0, -PI / 2.0, -PI / 2.0 + TAU * heat, 32, Color.WHITE, 7.0)


func draw_over(h: Heart, t: float) -> void:
	if h.phase != Heart.Phase.SHIELD or not h.state.has("beam"):
		return
	var ab: PackedVector2Array = beam(h)
	var a: Vector2 = ab[0] - h.position
	var b: Vector2 = ab[1] - h.position
	var on: float = h.state.beam
	FoeKit.eye(h, a, 34.0, Vector2.from_angle(h.state.dir))
	if on < 0.0:
		if on > -aim_time:
			FoeKit.aim_line(h, a, b, h.tell, shot_color)
		return
	var back: PackedVector2Array = h.state.back
	if back.size() == 2:
		b = back[0] - h.position
	FoeKit.beam(h, a, b, 26.0, shot_color, t)
	if back.size() == 2:
		FoeKit.beam(h, back[0] - h.position, back[1] - h.position, 20.0, GLASS, t)


func draw_mark(h: Heart, r: float, _t: float) -> void:
	for k: Vector2 in [Vector2(-0.2, -0.1), Vector2(0.22, 0.12)]:
		FoeKit.poly(h, [(k + Vector2(0, -0.36)) * r, (k + Vector2(0.16, 0)) * r, (k + Vector2(0, 0.36)) * r, (k + Vector2(-0.16, 0)) * r], GLASS, 5.0)
