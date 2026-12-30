@tool
class_name LasherBrain
extends EnemyBrain
## A floating shell with one long tentacle. It comes close, curls the tentacle back, then whips it
## back and forth through a wide arc in front of it, in one flowing motion. The tentacle hurts to touch at any time;
## hitting it hurts the Lasher.

@export_range(0, 2000, 10, "suffix:px") var keep: float = 260.0
@export_range(50, 1000, 10, "suffix:px") var length: float = 360.0
@export_group("Whip")
@export_range(0, 20, 0.1, "suffix:s") var every: float = 2.4
@export_range(0, 5, 0.05, "suffix:s") var wind_up: float = 0.75
## Starts within this.
@export_range(0, 1000, 10, "suffix:px") var near: float = 370.0
## Half the arc.
@export_range(0, 3.1, 0.05, "suffix:rad") var arc: float = 1.5
## One swing across, at its root; the tip is `lag` behind.
@export_range(0.05, 3, 0.01, "suffix:s") var lash: float = 0.5
@export_range(0, 0.75, 0.01, "suffix:s") var lag: float = 0.24
## Swings in a row, back and forth, without a stop.
@export_range(1, 6, 1) var lashes: int = 3
const LINKS: int = 18


func draw_reach() -> float:
	return length + 40.0


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var close: bool = to.length() < sight and not e.confused()
	var arm: FoeArm = e.state.get("arm")
	if arm == null:
		arm = FoeArm.new(e.position, Vector2.DOWN, length, LINKS, e.def.radius * 0.5, 6.0)
		e.state.arm = arm
		e.state.way = 1.0 if randf() < 0.5 else -1.0
		e.state.curl = 0.6
		e.aim = to.normalized()
	var way: float = e.state.way
	FoeKit.turn_to(e, e.aim.x, delta)
	var whipping: bool = float(e.state.get("left", 0.0)) > 0.0
	e.state.curl = move_toward(e.state.curl, 0.1 if whipping or e.tell > 0.0 else 0.6, delta * 1.6)
	if whipping:
		e.tell = 0.0
		e.state.left -= delta
		arm.turn_now(FoeArm.swing(lash * lashes - float(e.state.left), e.state.at, arc, way, lash), delta)
		Motions.brake(e, 4.0, delta)
		if e.state.left <= 0.0:  # (it swings on, slower, from there)
			e.fire = every
			e.state.way = -way
	else:
		e.fire -= delta if close or e.tell > 0.0 else 0.0
		if e.fire < wind_up and (e.tell > 0.0 or to.length() < near and close):
			if e.tell <= 0.0:
				e.fire = wind_up
				e.state.at = arm.near(to.angle())
				# It winds back whichever way is shorter.
				way = 1.0 if arm.angle < e.state.at else -1.0
				e.state.way = way
			e.tell = clampf(1.0 - e.fire / wind_up, 0.001, 1.0)
			if e.tell < 0.7:  # (then it's committed)
				e.aim = to.normalized()
				e.state.at += angle_difference(e.state.at, to.angle())
			Motions.brake(e, 4.0, delta)
			arm.ease_to(float(e.state.at) - way * arc, 9.0, delta)
			if e.fire <= 0.0:
				e.tell = 0.0
				# From just where it has got to, so nothing jumps.
				e.state.at = arm.angle + way * arc
				e.state.left = lash * lashes
				Sfx.play(&"release", e.position)
		else:
			e.fire = maxf(e.fire, wind_up * 0.9)
			e.tell = 0.0
			e.aim = e.aim.slerp(to.normalized(), 1.0 - exp(-4.0 * delta)) if to.length() > 1.0 else e.aim
			var trail: Vector2 = Vector2.DOWN * 90.0 - e.vel
			arm.ease_to(arm.near(trail.angle()) + 0.45 * sin(e.clock * 2.2), 3.2, delta)
			if close:
				Motions.keep_distance(e, to, keep, speed, 3.0, 0.8, delta)
			else:
				Motions.go_home(e, speed, 2.0, delta)
			Motions.separate(e, combat.enemies, length * 0.6, 700.0, delta)
			Motions.cap(e, speed, 1.0)
	arm.flow(e.position, lag, e.state.curl, e.clock, delta)
	var parts: PackedVector2Array = []
	var radii: PackedFloat32Array = []
	arm.add_parts(parts, radii, 1)
	e.parts = parts
	e.part_radius = radii


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var hot: Color = FoeKit.blink(col, e.tell)
	if e.tell > 0.0:  # where it will whip
		var a: float = e.aim.angle()
		for line: Array in [[FoeKit.INK, 7.0], [e.def.color.lightened(0.4), 3.0]]:
			var c: Color = Color(line[0], 0.3 + 0.7 * e.tell)
			e.draw_arc(Vector2.ZERO, length, a - arc * e.tell, a + arc * e.tell, 32, c, line[1])
	var arm: FoeArm = e.state.get("arm")
	if arm != null:
		FoeArm.draw(e, arm.shape(e), arm.r0, arm.r1, hot, float(e.state.way))
	var flip: float = -1.0 if e.aim.x < 0.0 else 1.0
	var bob: Vector2 = Vector2(0, sin(t * 2.4 + e.clock) * 2.0)
	for i: int in 3:  # little feelers under its face: they swing round after it
		var x: float = r * (0.35 + 0.28 * i)
		var root: Vector2 = FoeKit.carried(e, Vector2(x, r * 0.4), 0.2) + bob
		var end: Vector2 = FoeKit.carried(e, Vector2(x + sin(t * 5.0 + i - 0.8) * 8.0, r * 1.35), 1.0) + bob
		var mid: Vector2 = (root + end) * 0.5 + Vector2(sin(t * 5.0 + i) * 3.0, 0)
		e.draw_polyline([root, mid, end], FoeKit.INK, 7.0)
		e.draw_polyline([root, mid, end], hot, 3.0)
	e.draw_set_transform(bob, 0.0, Vector2(flip, 1.0))
	FoeKit.disc(e, Vector2(r * 0.55, r * 0.15), r * 0.62, hot, 4.0)
	FoeKit.eye(e, Vector2(r * 0.68, r * 0.02), r * 0.28, Vector2(e.aim.x * flip, e.aim.y))
	e.draw_set_transform(bob + FoeKit.carried(e, Vector2(-r * 0.25, -r * 0.1), 0.5), (FoeKit.trailing(e, 0.5) - flip) * 0.3, Vector2(flip, 1.0))
	var shell: PackedVector2Array = []
	for i: int in 15:  # a curled shell, widening to its mouth
		var a: float = lerpf(0.35, TAU - 0.35, i / 14.0)
		shell.append(Vector2.from_angle(-a) * r * lerpf(1.3, 1.0, i / 14.0))
	var plate: Color = FoeKit.CREAM.darkened(0.12) if e.flash <= 0.0 else Color.WHITE
	FoeKit.poly(e, shell, plate, 4.0)
	for i: int in 5:  # its stripes
		var a: float = -1.0 - i * 0.85
		e.draw_line(Vector2.from_angle(a) * r * 0.45, Vector2.from_angle(a - 0.25) * r * 1.08, e.def.color.darkened(0.25), 6.0)
	e.draw_arc(Vector2.ZERO, r * 0.4, 0.4, 5.6, 16, FoeKit.INK, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
