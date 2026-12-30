@tool
class_name OuroborosBrain
extends CycleBrain
## The Odd. A snake that has got hold of the wrong tail. It makes a ring round you and tightens it; the only way out is the gap between its mouth and its tail, and
## that goes round. Shoot any of it.

@export_range(3, 60, 1) var links: int = 22
@export_range(20, 1000, 5, "suffix:px") var wide: float = 290.0
@export_range(20, 1000, 5, "suffix:px") var tight: float = 62.0
@export_range(0.1, 20, 0.1, "suffix:s") var tightens: float = 3.6
@export_range(0, 20, 0.05, "suffix:rad/s") var goes_round: float = 1.25
## How much of the ring is missing.
@export_range(0, 3, 0.05, "suffix:rad") var gap: float = 0.95


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < 640.0


func wind(e: Enemy, combat: Combat, _to: Vector2) -> void:
	e.state.mid = combat.player.position
	e.state.from = e.position


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	e.state.a = (e.position - (e.state.mid as Vector2)).angle()
	e.state.closes = 0.0
	return tightens + 0.7


## The ring's radius now.
func ring(e: Enemy) -> float:
	return lerpf(wide, tight, smoothstep(0.25, 1.0, since(e) / tightens))


func act(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	e.state.a = float(e.state.a) + goes_round * delta
	e.state.closes = minf(1.0, float(e.state.closes) + delta * 1.6)
	var want: Vector2 = (e.state.mid as Vector2) + Vector2.from_angle(e.state.a) * ring(e)
	e.vel = ((want - e.position) * 14.0).limit_length(1300.0)


func always(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	if e.parts.is_empty():
		FoeKit.grow_body(e, links, 26.0, Vector2.RIGHT, e.def.radius * 0.9, e.def.radius * 0.45)
	if busy(e):
		var pts: PackedVector2Array = e.parts
		for i: int in links:
			var a: float = float(e.state.a) - (TAU - gap) * (i + 1) / links
			var on: Vector2 = (e.state.mid as Vector2) + Vector2.from_angle(a) * ring(e)
			pts[i] = pts[i].lerp(on, (1.0 - exp(-delta * 9.0)) * float(e.state.closes))
		e.parts = pts
	else:
		FoeKit.follow(e, 26.0)
	if e.confused():
		return
	for p: Vector2 in e.parts:
		if p.distance_to(combat.player.position) < e.def.radius * 0.6 + combat.player.radius():
			combat.hurt_player(((e.state.mid as Vector2) - p).normalized() if busy(e) else (combat.player.position - p).normalized())
			return


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	for i: int in range(e.parts.size() - 1, -1, -1):
		var c: Color = (col if i % 2 == 0 else col.darkened(0.3)) if e.flash <= 0.0 or absi(e.flash_part - i) > 1 else Color.WHITE
		FoeKit.disc(e, e.parts[i] - e.position, e.part_radius[i], c, 3.0)
	var d: Vector2 = Vector2.from_angle(float(e.state.get("a", 0.0)) + PI / 2.0) if busy(e) else e.vel.normalized()
	if d == Vector2.ZERO:
		d = Vector2.RIGHT
	if e.tell > 0.0 and e.state.has("mid"):
		e.draw_arc((e.state.mid as Vector2) - e.position, wide, 0.0, TAU, 64, Color(e.def.color, 0.2 + 0.5 * e.tell), 5.0)
	var bite: float = 0.35 + 0.25 * sin(t * 9.0)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, FoeArt.put([Vector2(-0.9, 0), Vector2(-0.6, s * 0.95), Vector2(0.6, s * 0.85), Vector2(1.7, s * 0.2), Vector2(0.5, 0)], Vector2.ZERO, d.angle() + s * bite, r), FoeKit.blink(col, e.tell), 3.0)
		FoeKit.eye(e, (d * 0.1 + d.orthogonal() * s * 0.62) * r, r * 0.26, d)
	return true
