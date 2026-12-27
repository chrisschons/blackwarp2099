@tool
class_name PowderkegBrain
extends EnemyBrain
## A very tough lump on two feet. It trudges toward you along the ground; near enough, it stops and
## blinks, faster and faster, then lets off a few rings of shots. Killing it sets off one more.

@export var shot: ProjectileDef
## It starts blinking within this.
@export_range(0, 2000, 10, "suffix:px") var near: float = 620.0
@export_range(0, 20, 0.1, "suffix:s") var every: float = 4.0
@export_range(0, 5, 0.1, "suffix:s") var fuse: float = 1.6
@export_range(1, 10, 1) var rings: int = 3
@export_range(4, 60, 1) var ring_shots: int = 18
@export_range(0, 2, 0.05, "suffix:s") var ring_gap: float = 0.28
@export_range(0, 1000, 10, "suffix:px/s") var shot_speed: float = 230.0


func moves_itself() -> bool:
	return true


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	var left: int = e.state.get("rings", 0)
	e.fire -= delta
	var vx: float = 0.0
	if left > 0:  # going off
		if e.fire <= 0.0:
			var k: int = rings - left
			FoeKit.ring(e, shot, ring_shots + k * 3, shot_speed * (1.0 + 0.18 * k), k * PI / ring_shots, Vector2(0, -e.def.radius * 0.2))
			combat.fx.ring(e.position, e.def.radius * 2.4, Color("#ff7a2e"))
			combat.add_shake(6.0)
			e.state.rings = left - 1
			e.fire = ring_gap if left > 1 else every
	elif e.fire <= fuse and (to.length() < near or e.tell > 0.0) and not e.confused():
		e.tell = 1.0 - maxf(0.0, e.fire) / fuse
		if e.fire <= 0.0:
			e.tell = 0.0
			e.state.rings = rings
	else:
		e.fire = maxf(e.fire, fuse)  # (waits with the fuse ready)
		e.tell = 0.0
		if to.length() < sight and absf(to.x) > 40.0:
			vx = signf(to.x) * speed
	e.state.step = float(e.state.get("step", 0.0)) + absf(vx) * delta
	FoeKit.walk(e, vx, e.def.radius, delta)


func died(e: Enemy, combat: Combat) -> void:
	FoeKit.ring(e, shot, ring_shots, shot_speed)
	combat.fx.ring(e.position, e.def.radius * 3.0, Color("#ff7a2e"))
	combat.add_shake(9.0)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var hot: Color = Color("#ff4a2e")
	var body: Color = FoeKit.blink(col, e.tell)
	var swell: float = 1.0 + e.tell * 0.14 + (0.06 * sin(t * 60.0) if e.tell > 0.0 else 0.0)
	var step: float = float(e.state.get("step", 0.0)) * 0.08
	for s: float in [-1.0, 1.0]:  # feet
		var lift: float = maxf(0.0, sin(step + (0.0 if s > 0.0 else PI))) * r * 0.2
		FoeKit.poly(e, [Vector2(s * r * 0.55 - r * 0.32, r * 0.75 - lift), Vector2(s * r * 0.55 + r * 0.32, r * 0.75 - lift),
			Vector2(s * r * 0.55 + r * 0.4, r - lift), Vector2(s * r * 0.55 - r * 0.4, r - lift)], col.darkened(0.45), 3.0)
	e.draw_set_transform(Vector2(0, -r * 0.1), 0.0, Vector2(swell, swell * 0.95))
	var hull: PackedVector2Array = []
	for i: int in 8:
		hull.append(Vector2.from_angle(TAU * (i + 0.5) / 8.0) * r)
	FoeKit.poly(e, hull, body, 4.0)
	for i: int in 3:  # bands, glowing through as it heats up
		var y: float = (i - 1) * r * 0.45
		e.draw_line(Vector2(-r * 0.85, y), Vector2(r * 0.85, y), FoeKit.INK.lerp(hot, e.tell), 5.0)
	for i: int in 6:  # vents all round
		var a: float = TAU * i / 6.0
		e.draw_circle(Vector2.from_angle(a) * r * 0.72, r * 0.1, FoeKit.INK.lerp(Color("#ffd447"), e.tell))
	FoeKit.disc(e, Vector2.ZERO, r * 0.34, hot.lerp(Color.WHITE, e.tell), 3.0)
	e.draw_set_transform(Vector2.ZERO)
	return true
