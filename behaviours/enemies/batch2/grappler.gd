@tool
class_name GrapplerBrain
extends CycleBrain
## The Fleet. A diver in a heavy suit with a harpoon gun. The hook is quick and long; if it gets you, it winds you in, hand over hand, to its drill.
## Mash to tear loose, or shoot it: enough damage and it drops you.

@export_range(0, 2000, 10, "suffix:px") var line_long: float = 780.0
@export_range(0, 5000, 10, "suffix:px/s") var hook_speed: float = 1250.0
@export_range(0, 2000, 10, "suffix:px/s") var winds: float = 210.0
@export_range(1, 60, 1) var presses: int = 9
## It drops you after losing this share of its health.
@export_range(0, 1, 0.01) var drops_at: float = 0.25


func draw_reach() -> float:
	return line_long


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)
	if not busy(e) and e.tell < 0.8:
		e.aim = to.normalized()


func can(_e: Enemy, _combat: Combat, to: Vector2) -> bool:
	return to.length() < line_long * 0.85


func begin(e: Enemy, _combat: Combat, _to: Vector2) -> float:
	e.state.out = 0.0
	e.state.back = false
	e.state.has = false
	Sfx.play(&"release", e.position)
	return 9.0


func act(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)
	var p: Player = combat.player
	if e.state.has:
		if not p.grip.held_by(e) or e.hp < float(e.state.hp) - e.max_hp * drops_at:
			stop(e)
			return
		var pull: float = winds * (0.4 + 1.2 * absf(sin(e.clock * 5.0)))
		p.velocity = Vector2.ZERO
		if to.length() > e.def.radius + 34.0:
			p.move_and_collide(-to.normalized() * pull * delta)
		else:
			e.state.drill = float(e.state.get("drill", 0.0)) + delta
			combat.hurt_player(to.normalized())
		e.state.out = to.length()
		e.aim = to.normalized()
		return
	var way: float = -1.0 if e.state.back else 1.0
	e.state.out = float(e.state.out) + way * hook_speed * delta
	var tip: Vector2 = e.position + e.aim * float(e.state.out)
	var solids: Solids = FoeKit.solids_of(e)
	if not e.state.back:
		if tip.distance_to(p.position) < p.radius() + 26.0 and HeldLook.grab(e, HeldLook.Kind.CLAW, presses, 6.0, FoeArt.STEEL_LIGHT):
			e.state.has = true
			e.state.hp = e.hp
		elif float(e.state.out) > line_long or (solids != null and solids.has_point_fast(tip)):
			e.state.back = true
	elif e.state.out <= 0.0:
		stop(e)


func done(e: Enemy, combat: Combat) -> void:
	if combat.player.grip.held_by(e):
		combat.player.grip.let_go()
	e.state.has = false
	e.state.out = 0.0


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var out: float = e.state.get("out", 0.0)
	var from: Vector2 = Vector2(0.5 * s, 0.05) * r
	if e.tell > 0.0:
		FoeKit.aim_line(e, from, e.aim * line_long * 0.9, e.tell, Color("#ff4f5e"))
	if out > r:
		var tip: Vector2 = e.aim * out
		e.draw_line(from, tip, FoeKit.INK, 9.0)
		var n: int = int(out / 16.0)
		for i: int in n:
			e.draw_circle(from.lerp(tip, float(i) / n), 3.0, FoeArt.STEEL_LIGHT)
		if not e.state.get("has", false):
			for k: float in [-0.7, 0.7]:
				FoeKit.limb(e, [tip - e.aim * 12.0, tip + e.aim.rotated(k) * 24.0, tip + e.aim * 34.0], 6.0, 2.0, FoeArt.STEEL_LIGHT)
	for i: int in 3:  # bubbles
		var u: float = fmod(t * 0.6 + i / 3.0, 1.0)
		e.draw_arc(Vector2(-0.5 * s * r + sin(t * 4.0 + i) * 5.0, -r * (1.2 + u * 1.6)), 5.0 * (1.0 - u) + 2.0, 0.0, TAU, 10, Color(1, 1, 1, 1.0 - u), 2.0)
	for leg: float in [-0.35, 0.35]:
		FoeKit.limb(e, [Vector2(leg, 0.7) * r, Vector2(leg + 0.05 * sin(t * 3.0 + leg * 9.0), 1.3) * r], r * 0.24, r * 0.2, col.darkened(0.3))
		FoeArt.box(e, Vector2(leg + 0.1 * s, 1.5) * r, Vector2(0.32, 0.15) * r, FoeArt.STEEL, 0.0, 3.0)
	FoeArt.box(e, Vector2(0, 0.2) * r, Vector2(0.72, 0.62) * r, col, 0.0, 4.0)
	FoeKit.disc(e, Vector2(0, -0.7) * r, r * 0.72, FoeKit.blink(FoeArt.HOT.darkened(0.15), e.tell), 4.0)
	FoeKit.disc(e, Vector2(0.24 * s, -0.7) * r, r * 0.42, Color("#1b2c46"), 4.0)
	e.draw_circle(Vector2(0.3 * s, -0.7) * r, r * 0.13, Color("#ff4f5e"))
	e.draw_set_transform(from, e.aim.angle())
	FoeArt.box(e, Vector2(r * 0.4, 0), Vector2(0.65, 0.26) * r, FoeArt.STEEL, 0.0, 4.0)
	e.draw_set_transform(Vector2.ZERO)
	var bit: Vector2 = Vector2(0.95 * s, 0.55) * r
	FoeKit.poly(e, [bit + Vector2(-0.35 * s, -0.3) * r, bit + Vector2(0.75 * s, 0) * r, bit + Vector2(-0.35 * s, 0.3) * r], FoeArt.STEEL_LIGHT, 3.0)
	for i: int in 2:
		var x: float = -0.2 + 0.35 * i + 0.17 * fmod(t * 6.0, 1.0)
		e.draw_line(bit + Vector2(x * s, -0.26 + x * 0.26) * r, bit + Vector2((x + 0.12) * s, 0.24 - x * 0.26) * r, FoeKit.INK, 3.0)
	return true
