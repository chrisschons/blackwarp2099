@tool
class_name SundewBrain
extends CycleBrain
## The Overgrowth. A wheel of sticky arms on a wall. They reach for whoever is near; each one that touches you sticks, and slows you,
## and then the whole wheel curls shut on you. Shoot the drops off its arms to clear a way (each comes back).

@export_range(3, 20, 1) var arms: int = 9
@export_range(0, 1000, 10, "suffix:px") var arm_long: float = 260.0
@export_range(0, 5, 0.05, "suffix:s") var curls: float = 0.5


func draw_reach() -> float:
	return arm_long + 40.0


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < arm_long * 0.95


## Where the tip of arm i is, from its middle.
func tip(e: Enemy, i: int) -> Vector2:
	var up: Vector2 = FoeArt.up_of(e)
	var a: float = up.angle() + (i - (arms - 1) * 0.5) * 2.7 / arms
	var to: Vector2 = Combat.current.player.position - e.position
	var near: float = clampf(1.4 - to.length() / arm_long, 0.0, 1.0)
	a = lerp_angle(a + 0.12 * sin(e.clock * 1.6 + i), to.angle(), near * (0.35 + 0.55 * float(e.state.get("curl", 0.0))))
	return Vector2.from_angle(a) * arm_long * (0.62 + 0.25 * near + 0.08 * sin(e.clock * 2.2 + i * 1.9)) * (1.0 - 0.45 * float(e.state.get("curl", 0.0)))


func always(e: Enemy, combat: Combat, _to: Vector2, delta: float) -> void:
	e.state.curl = move_toward(float(e.state.get("curl", 0.0)), 1.0 if busy(e) else 0.0, delta * (6.0 if busy(e) else 1.5))
	var pts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	for i: int in arms:
		var p: Vector2 = e.position + tip(e, i)
		pts.append(p)
		radii.append(11.0)
		if p.distance_to(combat.player.position) < 26.0 and not e.confused():
			combat.player.webs.hold("dew %d" % i, 0.7)
	e.parts = pts
	e.part_radius = radii


func begin(e: Enemy, combat: Combat, to: Vector2) -> float:
	if to.length() < arm_long:
		combat.hurt_player(to.normalized())
	combat.fx.ring(e.position, arm_long * 0.9, e.def.color)
	Sfx.play(&"beast_swipe", e.position)
	return curls


func draw(e: Enemy, col: Color, _ink: Color, _t: float) -> bool:
	var r: float = e.def.radius
	if e.tell > 0.0:
		e.draw_circle(Vector2.ZERO, arm_long * 0.95, Color(e.def.color, 0.06 + 0.14 * e.tell))
	for i: int in arms:
		var p: Vector2 = tip(e, i)
		FoeArt.stem(e, Vector2.ZERO, p, 26.0 * (1.0 if i % 2 == 0 else -1.0) * (1.0 - float(e.state.get("curl", 0.0))), r * 0.2, r * 0.1, FoeKit.blink(col, e.tell))
		for j: int in 3:
			e.draw_circle(p * (0.45 + j * 0.18), 4.0, FoeArt.FLESH)
		FoeKit.disc(e, p, 11.0, Color("#ff9fc0"), 3.0)
		e.draw_circle(p + Vector2(-3, -3), 3.0, Color.WHITE)
	FoeKit.disc(e, Vector2.ZERO, r * 0.8, col.darkened(0.2), 4.0)
	FoeKit.eye(e, Vector2.ZERO, r * 0.45, Combat.current.player.position - e.position)
	return true
