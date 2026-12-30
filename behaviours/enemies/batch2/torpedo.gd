@tool
class_name TorpedoBrain
extends EnemyBrain
## The Fleet. A missile with a grin that never lets up: it steers after you, slowly at first, faster and faster, and turns worse the faster it goes. It
## blows up on whatever it hits, its friends too.

@export_range(0, 3000, 10, "suffix:px/s") var fastest: float = 620.0
@export_range(0, 20, 0.1, "suffix:s") var gets_there: float = 5.0
@export_range(0, 20, 0.1, "suffix:rad/s") var turn: float = 2.9
@export_range(0, 500, 5, "suffix:px") var blast: float = 105.0


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	if not e.state.has("a"):
		e.state.a = to.angle() + randf_range(-0.8, 0.8)
		e.state.t = 0.0
	e.state.t = float(e.state.t) + delta
	var k: float = clampf(float(e.state.t) / gets_there, 0.0, 1.0)
	if not e.confused():
		e.state.a = rotate_toward(e.state.a, to.angle(), turn * lerpf(1.0, 0.42, k) * delta)
	var v: float = lerpf(speed, fastest, k * k)
	e.position += Vector2.from_angle(e.state.a) * v * delta
	e.tell = clampf(1.0 - to.length() / 260.0, 0.0, 1.0)
	if e.position.distance_to(combat.player.position) < e.def.radius + combat.player.radius() + 4.0:
		_blow(e, combat)
		return
	var solids: Solids = FoeKit.solids_of(e)
	var room: Area = Area.current(e)
	if float(e.state.t) > 0.5 and ((solids != null and solids.has_point_fast(e.position)) or (room != null and not Rect2(Vector2.ZERO, room.size).has_point(e.position))):
		_blow(e, combat)


func _blow(e: Enemy, combat: Combat) -> void:
	if e.hp > 0.0:
		combat.damage_enemy(e, e.hp + 1.0, Vector2.ZERO, 0.0)


func died(e: Enemy, _combat: Combat) -> void:
	FoeBlast.burst(e, e.position, blast, e.def.color, true, 14.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("a", 0.0)
	var up: float = -1.0 if cos(a) < 0.0 else 1.0
	e.draw_set_transform(Vector2.ZERO, a, Vector2(1.0, up))
	var far: float = r * (1.6 + 0.5 * sin(t * 50.0)) + r * 1.5 * clampf(float(e.state.get("t", 0.0)) / gets_there, 0.0, 1.0)
	e.draw_colored_polygon([Vector2(-1.5 * r, -r * 0.45), Vector2(-1.5 * r - far, 0), Vector2(-1.5 * r, r * 0.45)], FoeArt.HOT)
	for s: float in [-1.0, 1.0]:
		FoeKit.poly(e, FoeArt.put([Vector2(-1.6, s * 1.15), Vector2(-0.7, s * 0.5), Vector2(-1.4, s * 0.4)], Vector2.ZERO, 0.0, r), FoeArt.STEEL, 3.0)
	FoeKit.poly(e, FoeArt.put([Vector2(-1.5, -0.6), Vector2(0.8, -0.65), Vector2(1.45, -0.35), Vector2(1.7, 0), Vector2(1.45, 0.35), Vector2(0.8, 0.65), Vector2(-1.5, 0.6)], Vector2.ZERO, 0.0, r), FoeKit.blink(col, e.tell), 3.0)
	FoeKit.eye(e, Vector2(0.75, -0.22) * r, r * 0.28, Vector2.RIGHT, FoeKit.INK)
	FoeKit.poly(e, FoeArt.put([Vector2(0.2, 0.12), Vector2(1.45, 0.02), Vector2(1.2, 0.42), Vector2(0.4, 0.46)], Vector2.ZERO, 0.0, r), FoeKit.CREAM, 2.0)
	for i: int in 3:
		e.draw_line(Vector2(0.48 + i * 0.28, 0.08) * r, Vector2(0.5 + i * 0.26, 0.45) * r, FoeKit.INK, 2.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
