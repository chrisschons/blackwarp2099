@tool
class_name PinwheelBrain
extends EnemyBrain
## A hub with arms that never stop turning, each firing from its tip: the shots make a spiral. It
## turns the other way after each volley.

@export_range(2, 8, 1) var arms: int = 4
@export_range(0, 5, 0.05) var arm_length: float = 1.9
@export_range(0, 10, 0.05, "suffix:rad/s") var turn: float = 1.3
@export var shot: ProjectileDef
@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.0
@export_range(0, 10, 0.1, "suffix:s") var volley: float = 2.2
@export_range(0, 1, 0.01, "suffix:s") var gap: float = 0.16
@export_range(0, 2000, 10, "suffix:px/s") var shot_speed: float = 210.0
const TELL: float = 0.6


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var near: bool = to.length() < sight and not e.confused()
	var left: float = e.state.get("volley", 0.0)
	var way: float = e.state.get("way", 1.0)
	e.state.a = float(e.state.get("a", 0.0)) + turn * way * delta * (1.0 if left > 0.0 else 0.4)
	var r: float = e.def.radius
	var tips: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in arms:
		tips.append(e.position + Vector2.from_angle(e.state.a + TAU * i / arms) * r * arm_length)
		radii.append(r * 0.42)
	e.parts = tips
	e.part_radius = radii
	e.fire -= delta
	e.tell = 0.0
	if left > 0.0:
		e.state.volley = left - delta
		if e.fire <= 0.0:
			e.fire = gap
			for i: int in arms:
				var d: Vector2 = Vector2.from_angle(e.state.a + TAU * i / arms)
				e.shoot(shot, d * shot_speed, d * r * (arm_length + 0.4))
		if e.state.volley <= 0.0:
			e.state.way = -way
			e.fire = every
	elif near:
		if e.fire < TELL:
			e.tell = 1.0 - maxf(0.0, e.fire) / TELL
		if e.fire <= 0.0:
			e.state.volley = volley
	else:
		e.fire = maxf(e.fire, TELL)
	Motions.wander(e, speed, 2.0, 1.2, 1.6, delta)
	if near:
		Motions.keep_distance(e, to, 330.0, speed, 1.5, 1.0, delta)
	Motions.cap(e, speed, 1.0)


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	var a: float = e.state.get("a", 0.0)
	var hot: Color = FoeKit.blink(col, e.tell)
	for i: int in arms:
		var d: Vector2 = Vector2.from_angle(a + TAU * i / arms)
		var side: Vector2 = d.orthogonal() * r * 0.24
		FoeKit.poly(e, [d * r * 0.6 + side * 1.6, d * r * arm_length + side, d * r * arm_length - side, d * r * 0.6 - side * 1.6], col.darkened(0.35), 3.0)
		FoeKit.disc(e, d * r * arm_length, r * 0.42, hot, 3.0)
		e.draw_circle(d * r * (arm_length + 0.15), r * 0.17, FoeKit.INK)
	var hub: PackedVector2Array = []
	for i: int in arms * 2:
		hub.append(Vector2.from_angle(a + TAU * i / (arms * 2)) * r * (1.0 if i % 2 == 0 else 0.8))
	FoeKit.poly(e, hub, col, 3.0)
	FoeKit.eye(e, Vector2.ZERO, r * 0.42, Vector2.from_angle(-a * 2.0) * 0.8)
	return true
