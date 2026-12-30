@tool
class_name CryoBrain
extends CycleBrain
## The Cold. A robed thing with a lantern of cold. It breathes a cone of frost: stay in it and the frost builds up on you (the ring round you), and
## then you're in a block of ice, and it swings the lantern. Mash to break out. Leave the cone and it thaws.

@export_range(0, 20, 0.1, "suffix:s") var breath: float = 2.6
@export_range(0, 2000, 10, "suffix:px") var reach: float = 540.0
@export_range(0, 1.5, 0.05, "suffix:rad") var arc: float = 0.36
@export_range(0, 5, 0.05, "suffix:rad/s") var turn: float = 0.75
## In the breath this long, and you're frozen.
@export_range(0.05, 5, 0.05, "suffix:s") var freezes: float = 0.75
@export_range(1, 60, 1) var presses: int = 10
@export_range(0, 20, 0.1, "suffix:s") var holds: float = 4.0


func draw_reach() -> float:
	return reach


func always(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)
	if not busy(e):
		e.state.cold = maxf(0.0, float(e.state.get("cold", 0.0)) - delta)
	if combat.player.grip.held_by(e):  # over it comes, to hit the block
		e.vel += (to.normalized() * speed * 1.4 - e.vel) * minf(1.0, 5.0 * delta)
		e.state.swing = float(e.state.get("swing", 0.0)) + delta
		if to.length() < e.def.radius + 46.0 and e.state.swing > 0.7:
			e.state.swing = 0.0
			combat.hurt_player(to.normalized())
			combat.add_shake(4.0)
			Sfx.play(&"ice_shatter", combat.player.position)
	else:
		e.state.swing = 0.0


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	if not combat.player.grip.held_by(e):
		super.cruise(e, combat, to, delta)


func can(e: Enemy, combat: Combat, to: Vector2) -> bool:
	return to.length() < reach * 0.92 and not combat.player.grip.held_by(e)


func begin(e: Enemy, _combat: Combat, to: Vector2) -> float:
	e.state.a = to.angle()
	Sfx.play(&"charge", e.position)
	return breath


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 4.0, delta)
	e.state.a = rotate_toward(e.state.a, to.angle(), turn * delta)
	var inside: bool = to.length() < reach and absf(angle_difference(e.state.a, to.angle())) < arc \
		and FoeKit.beam_length(FoeKit.solids_of(e), e.position, to.normalized(), to.length()) > to.length() - 24.0
	e.state.cold = clampf(float(e.state.get("cold", 0.0)) + (delta if inside else -delta * 0.8), 0.0, freezes)
	if inside:
		combat.player.webs.hold("frost", 0.15)
	if e.state.cold >= freezes and HeldLook.grab(e, HeldLook.Kind.ICE, presses, holds):
		e.state.cold = 0.0
		stop(e)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var a: float = e.state.get("a", 0.0)
	if busy(e):
		var cone: PackedVector2Array = [Vector2.ZERO]
		for i: int in 9:
			cone.append(Vector2.from_angle(a + lerpf(-arc, arc, i / 8.0)) * reach)
		e.draw_colored_polygon(cone, Color(FoeArt.ICE, 0.22))
		for i: int in 22:
			var u: float = fposmod(i * 0.618 + t * 1.5, 1.0)
			var p: Vector2 = Vector2.from_angle(a + arc * 0.9 * (2.0 * fmod(i * 0.37, 1.0) - 1.0)) * reach * u
			var k: float = 4.0 + 9.0 * u
			for j: int in 3:
				var d: Vector2 = Vector2.from_angle(j * PI / 3.0 + t * 2.0 + i) * k
				e.draw_line(p - d, p + d, Color(1, 1, 1, minf(1.0, (1.0 - u) * 3.0)), 3.0)
	elif e.tell > 0.0:
		var to: float = (Combat.current.player.position - e.position).angle()
		e.draw_colored_polygon([Vector2.ZERO, Vector2.from_angle(to - arc) * reach, Vector2.from_angle(to + arc) * reach], Color(FoeArt.ICE, 0.05 + 0.12 * e.tell))
	var cold: float = float(e.state.get("cold", 0.0)) / freezes
	if cold > 0.0:
		var p: Vector2 = Combat.current.player.position - e.position
		e.draw_arc(p, 50.0, -PI / 2.0, -PI / 2.0 + TAU * cold, 32, FoeKit.INK, 11.0)
		e.draw_arc(p, 50.0, -PI / 2.0, -PI / 2.0 + TAU * cold, 32, Color.WHITE.lerp(FoeArt.ICE, 0.5), 6.0)
	var hem: PackedVector2Array = [Vector2(0.1 * s, -1.25) * r, Vector2(0.65, -0.6) * r]  # the robe
	for i: int in 7:
		hem.append(Vector2(lerpf(1.0, -1.0, i / 6.0) * r, r * (1.5 + (0.22 if i % 2 == 0 else -0.05) + 0.08 * sin(t * 4.0 + i))))
	hem.append(Vector2(-0.65, -0.6) * r)
	FoeKit.poly(e, hem, FoeKit.blink(col, e.tell), 4.0)
	FoeKit.disc(e, Vector2(0.12 * s, -0.55) * r, r * 0.42, Color("#1b2c46"), 3.0)
	for i: float in [-0.05, 0.3]:
		e.draw_circle(Vector2(i * s, -0.58) * r, r * 0.09, Color.WHITE)
	for i: int in 3:
		FoeArt.shard(e, Vector2((-0.3 + i * 0.3) * s, -1.0) * r, -PI / 2.0 + (i - 1) * 0.4 * s, r * 0.8, r * 0.28)
	var hold: Vector2 = Vector2(0.95 * s, 0.1 - 0.35 * e.tell - 0.9 * sin(clampf(float(e.state.get("swing", 0.0)), 0.0, 0.7) / 0.7 * PI)) * r
	FoeKit.limb(e, [Vector2(0.4 * s, -0.1) * r, hold], r * 0.16, r * 0.13, col.darkened(0.2))
	e.draw_line(hold, hold + Vector2(0, r * 0.35), FoeKit.INK, 4.0)
	FoeKit.disc(e, hold + Vector2(0, r * 0.62), r * 0.32, FoeArt.ICE.lerp(Color.WHITE, 0.5 + 0.5 * sin(t * 7.0)), 4.0)
	return true
