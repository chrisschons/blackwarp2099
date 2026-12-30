@tool
class_name CymbalBrain
extends CycleBrain
## The Loud. A crash cymbal on edge. It spins up, flies at you, and rings when it hits something: a full ring of sound off the wall
## (or off you).

@export_range(0, 3000, 10, "suffix:px/s") var dash: float = 1050.0
@export_range(0, 5, 0.05, "suffix:s") var flies: float = 0.8


func wind(e: Enemy, _combat: Combat, to: Vector2) -> void:
	e.aim = to.normalized()


func winding(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	super.winding(e, combat, to, delta)
	if e.tell < 0.75:
		e.aim = to.normalized()


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	e.state.rung = false
	Sfx.play(&"release", e.position)
	return flies


func act(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	if e.state.rung:
		Motions.brake(e, 5.0, delta)
		return
	e.vel = e.aim * dash
	var solids: Solids = FoeKit.solids_of(e)
	var room: Area = Area.current(e)
	var next: Vector2 = e.position + e.aim * (e.def.radius + 12.0)
	if (solids != null and solids.has_point_fast(next)) or (room != null and not Rect2(Vector2.ZERO, room.size).has_point(next)):
		_ring(e)
		e.vel = -e.aim * 260.0


func touched(e: Enemy) -> void:
	if busy(e) and not e.state.rung:
		_ring(e)


func _ring(e: Enemy) -> void:
	e.state.rung = true
	e.state.shiver = 1.0
	SonicWave.sing(e, e.position, 0.0, PI, 430.0, 420.0, e.def.color, { "r": e.def.radius, "lines": 5, "thick": 4.0, "wobble": 8.0, "pitch": 30.0 })
	Combat.current.add_shake(4.0)
	Sfx.play(&"ice_shatter", e.position)


func always(e: Enemy, _combat: Combat, _to: Vector2, delta: float) -> void:
	e.state.shiver = move_toward(float(e.state.get("shiver", 0.0)), 0.0, delta * 1.6)
	e.state.spin = float(e.state.get("spin", 0.0)) + delta * (3.0 + 30.0 * e.tell + (30.0 if busy(e) else 0.0))


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var shiver: float = e.state.get("shiver", 0.0)
	var flat: float = lerpf(0.45 + 0.25 * sin(t * 3.0), 0.16, 1.0 if busy(e) else e.tell) + 0.2 * shiver * sin(t * 80.0)
	e.draw_set_transform(Vector2.ZERO, e.aim.angle() if busy(e) or e.tell > 0.0 else 0.25 * sin(t * 2.0), Vector2(1.0, maxf(0.08, absf(flat))))
	FoeKit.disc(e, Vector2.ZERO, r * 1.25, FoeKit.blink(col, e.tell), 6.0)
	for k: float in [1.0, 0.75, 0.52]:
		e.draw_arc(Vector2.ZERO, r * k, 0.0, TAU, 32, col.darkened(0.3), 3.0)
	var g: float = e.state.get("spin", 0.0)
	e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(g) * r * 1.15, Vector2.from_angle(g + 0.3) * r * 1.15], col.lightened(0.6))
	e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(g + PI) * r * 1.15, Vector2.from_angle(g + PI + 0.3) * r * 1.15], col.lightened(0.6))
	FoeKit.disc(e, Vector2.ZERO, r * 0.35, col.darkened(0.15), 5.0)
	e.draw_set_transform(Vector2.ZERO)
	FoeKit.eye(e, Vector2.ZERO, r * 0.24, e.aim)
	return true
