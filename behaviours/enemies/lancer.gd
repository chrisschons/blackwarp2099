@tool
class_name LancerBrain
extends EnemyBrain
## A living spear. It lines up on you, holds, and goes straight across the room until it hits
## terrain, where it sticks, stuck fast and helpless for a moment.

@export_range(0, 10, 0.1, "suffix:s") var every: float = 2.2
@export_range(0, 3, 0.05, "suffix:s") var aim_time: float = 0.9
@export_range(0, 5000, 10, "suffix:px/s") var dash_speed: float = 1250.0
@export_range(0, 5000, 50, "suffix:px") var dash_reach: float = 2000.0
@export_range(0, 5, 0.1, "suffix:s") var stuck_time: float = 1.3
@export_range(0, 1000, 10, "suffix:px") var keep: float = 420.0


func moves_itself() -> bool:
	return true


func draw_reach() -> float:
	return dash_reach


func think(e: Enemy, combat: Combat, delta: float) -> void:
	var solids: Solids = FoeKit.solids_of(e)
	if solids == null:
		return
	var to: Vector2 = combat.player.position - e.position
	var a: float = e.state.get("a", to.angle())
	e.state.t = float(e.state.get("t", every * randf())) - delta
	e.tell = 0.0
	match e.state.get("mode", &"fly"):
		&"fly":
			var near: bool = to.length() < sight and not e.confused()
			if near:
				a = rotate_toward(a, to.angle(), 5.0 * delta)
				Motions.keep_distance(e, to, keep, speed, 3.0, 1.0, delta)
				Motions.circle(e, to, keep, speed, 1.4, 0.0, delta)
			else:
				Motions.go_home(e, speed, 2.0, delta)
			Motions.separate(e, combat.enemies, 90.0, 700.0, delta)
			Motions.cap(e, speed, 1.0)
			e.vel *= exp(-delta * 2.0)
			e.position = solids.push_out(e.position + e.vel * delta, e.def.radius)
			if near and e.state.t <= 0.0:
				e.state.mode = &"aim"
				e.state.t = aim_time
		&"aim":
			e.tell = 1.0 - maxf(0.0, e.state.t) / aim_time
			if e.state.t > aim_time * 0.35:
				a = rotate_toward(a, to.angle(), 4.0 * delta)
			e.state.len = FoeKit.beam_length(solids, e.position, Vector2.from_angle(a), dash_reach)
			if e.state.t <= 0.0:
				e.state.mode = &"dash"
				e.state.t = dash_reach / dash_speed
				Sfx.play(&"release", e.position)
		&"dash":
			var d: Vector2 = Vector2.from_angle(a)
			for i: int in 3:  # (small steps, so it can't go through a thin wall)
				e.position += d * dash_speed * delta / 3.0
				if solids.has_point_fast(e.position + d * e.def.radius * 1.4):
					e.state.mode = &"stuck"
					e.state.t = stuck_time
					combat.terrain_hit(e.position + d * e.def.radius * 1.8, 40.0, 2.0, false, 8)
					combat.fx.play(EffectDef.find(&"dust-puff"), { "at": e.position + d * e.def.radius * 1.5, "dir": -d })
					combat.add_shake(4.0)
					break
			if e.state.mode == &"dash" and e.state.t <= 0.0:
				_free(e)
		&"stuck":
			if e.state.t <= 0.0:
				e.vel = -Vector2.from_angle(a) * speed
				_free(e)
	e.state.a = a
	FoeKit.keep_in(e, e.def.radius)


func _free(e: Enemy) -> void:
	e.state.mode = &"fly"
	e.state.t = every


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var mode: StringName = e.state.get("mode", &"fly")
	var a: float = e.state.get("a", 0.0)
	if mode == &"stuck":
		a += sin(t * 45.0) * 0.06
	e.draw_set_transform(Vector2.ZERO, a)
	if mode == &"aim":
		FoeKit.aim_line(e, Vector2(r * 2.0, 0), Vector2(e.state.get("len", 0.0), 0), e.tell, e.def.color)
	if mode == &"dash":
		e.draw_colored_polygon([Vector2(-r * 6.0, 0), Vector2(0, -r * 0.6), Vector2(0, r * 0.6)], Color(e.def.color, 0.45))
	for s: float in [-1.0, 1.0]:  # tail fins, folded back as it aims
		FoeKit.poly(e, [Vector2(-r * 0.6, s * r * 0.3), Vector2(-r * 1.7, s * r * lerpf(1.3, 0.6, e.tell)), Vector2(-r * 1.3, s * r * 0.15)], col.darkened(0.35), 3.0)
	FoeKit.poly(e, [Vector2(r * 2.1, 0), Vector2(r * 0.4, -r * 0.55), Vector2(-r * 1.2, -r * 0.3), Vector2(-r * 1.2, r * 0.3), Vector2(r * 0.4, r * 0.55)], FoeKit.blink(col, e.tell), 3.0)
	e.draw_line(Vector2(r * 0.5, 0), Vector2(r * 2.0, 0), Color(1, 1, 1, 0.7), 2.0)
	FoeKit.eye(e, Vector2(-r * 0.1, 0), r * 0.27, Vector2.RIGHT)
	e.draw_set_transform(Vector2.ZERO)
	return true
