@tool
class_name VinylBrain
extends CycleBrain
## The Loud. A record that plays itself. It skims away from you in a long curve and comes back through where you were, and
## leaves its groove behind it: a line of sound that hangs in the air for a moment.

@export_range(0, 10, 0.05, "suffix:s") var spins: float = 1.7
@export_range(0, 2000, 10, "suffix:px") var out: float = 520.0
@export_range(0, 10, 0.05, "suffix:s") var groove: float = 0.8


func draw_reach() -> float:
	return 700.0


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.from = e.position
	e.state.dir = to.normalized()
	e.state.bow = 1.0 if randf() < 0.5 else -1.0
	Sfx.play(&"release", e.position)
	return spins


## Where it is `u` of the way (0 to 1): a loop out past you and back.
func on_loop(e: Enemy, u: float) -> Vector2:
	var d: Vector2 = e.state.dir
	return (e.state.from as Vector2) + d * sin(u * PI) * out * 1.25 + d.orthogonal() * float(e.state.bow) * sin(u * TAU) * out * 0.42


func act(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	var u: float = since(e) / spins
	e.vel = (on_loop(e, u) - e.position).limit_length(1500.0 * delta) / maxf(delta, 0.0001)


func always(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	var trail: Array = e.state.get("groove", [])
	if busy(e) and (trail.is_empty() or (trail[-1].p as Vector2).distance_to(e.position) > 22.0):
		trail.append({ "p": e.position, "t": groove })
	for i: int in range(trail.size() - 1, -1, -1):
		trail[i].t -= delta
		if trail[i].t <= 0.0:
			trail.remove_at(i)
	e.state.groove = trail
	for i: int in range(1, trail.size()):
		if (trail[i].p as Vector2).distance_to(trail[i - 1].p) < 60.0 and trail[i].t < groove - 0.08 and FoeKit.hurt_line(combat, trail[i - 1].p, trail[i].p, 7.0):
			break


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var trail: Array = e.state.get("groove", [])
	var pts: PackedVector2Array = []
	for i: int in trail.size():
		var p: Vector2 = trail[i].p
		var side: Vector2 = ((trail[mini(i + 1, trail.size() - 1)].p as Vector2) - (trail[maxi(0, i - 1)].p as Vector2)).orthogonal().normalized()
		pts.append(p - e.position + side * sin(i * 2.1 + t * 30.0) * 9.0 * trail[i].t / groove)
	if pts.size() > 1:
		e.draw_polyline(pts, FoeKit.INK, 13.0)
		e.draw_polyline(pts, e.def.color, 7.0)
		e.draw_polyline(pts, Color.WHITE, 2.5)
	FoeKit.disc(e, Vector2.ZERO, r, FoeArt.AMP if e.flash <= 0.0 else Color.WHITE, 3.0)
	for k: float in [0.86, 0.74, 0.62]:
		e.draw_arc(Vector2.ZERO, r * k, 0.0, TAU, 28, Color("#5d566c"), 1.5)
	var a: float = t * (6.0 + 20.0 * e.tell + (22.0 if busy(e) else 0.0))
	for s: float in [0.0, PI]:
		e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(a + s) * r * 0.94, Vector2.from_angle(a + s + 0.35) * r * 0.94], Color(1, 1, 1, 0.25))
	FoeKit.disc(e, Vector2.ZERO, r * 0.46, FoeKit.blink(col, e.tell), 3.0)
	FoeKit.eye(e, Vector2.ZERO, r * 0.26, Vector2.from_angle(a * 0.2))
	return true
