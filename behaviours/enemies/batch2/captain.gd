@tool
class_name CaptainBrain
extends BossBrain
## The Fleet. A soldier three times the size of the others, always side-on to you. Three moves by turns: a shoulder rack that lets out little missiles, a
## long burst he walks up and down, and a flying slash with a blade as long as he is. He also rides on the gunship's deck (TrooperBrain.post).

@export var shot: ProjectileDef
@export var missile: EnemyDef
@export_range(0, 2000, 10, "suffix:px") var keep: float = 430.0
@export_range(1, 12, 1) var missiles: int = 3
@export_range(1, 60, 1) var burst: int = 14
@export_range(0, 3000, 10, "suffix:px/s") var shot_speed: float = 560.0
@export_range(0, 3000, 10, "suffix:px/s") var dash: float = 1350.0


func attacks() -> Array[StringName]:
	return [&"burst", &"missiles", &"slash"]


func draw_reach() -> float:
	return 500.0


func start(e: Enemy, _combat: Combat) -> void:
	e.state.turn = randi() % 3
	if e.has_meta(&"ride"):
		e.state.ride = e.get_meta(&"ride")


func begin(e: Enemy, _combat: Combat, attack: StringName) -> void:
	if attack == &"slash" and TrooperBrain.posted(e):
		attack = &"burst"
	e.state.next = 0.0
	go(e, StringName("aim_" + attack), 0.7 if attack != &"slash" else 0.85)


func always(e: Enemy, combat: Combat, delta: float) -> void:
	if e.state.mode != &"slash":
		FoeKit.turn_to(e, combat.player.position.x - e.position.x, delta)
	e.state.kick = move_toward(float(e.state.get("kick", 0.0)), 0.0, delta * 8.0)
	if TrooperBrain.posted(e):
		e.position = (e.state.ride as Enemy).position + (e.get_meta(&"off") as Vector2)
		e.vel = Vector2.ZERO


func idle(e: Enemy, combat: Combat, delta: float) -> void:
	var to: Vector2 = combat.player.position - e.position
	glide(e, combat.player.position + Vector2(-FoeArt.side_of(to) * keep, sin(e.clock) * 90.0), delta)


func act(e: Enemy, combat: Combat, delta: float, mode: StringName) -> void:
	var to: Vector2 = combat.player.position - e.position
	var t: float = e.state.t
	match mode:
		&"aim_burst", &"aim_missiles", &"aim_slash":
			var whole: float = 0.85 if mode == &"aim_slash" else 0.7
			e.tell = clampf(1.0 - t / whole, 0.001, 1.0)
			e.vel *= exp(-delta * 5.0)
			e.aim = to.normalized() if e.tell < 0.8 else e.aim
			if t <= 0.0:
				e.tell = 0.0
				go(e, StringName(String(mode).trim_prefix("aim_")), { &"aim_burst": burst * 0.07, &"aim_missiles": missiles * 0.16, &"aim_slash": 0.42 }[mode])
				Sfx.play(&"release", e.position)
		&"burst":
			e.aim = Vector2.from_angle(rotate_toward(e.aim.angle(), to.angle(), 0.9 * delta))
			e.state.next -= delta
			while e.state.next <= 0.0:
				e.state.next += 0.07
				e.state.kick = 1.0
				e.shoot(shot, e.aim.rotated(randf_range(-0.05, 0.05)) * shot_speed, e.aim * e.def.radius * 1.9)
			if t <= 0.0:
				rest(e)
		&"missiles":
			e.state.next -= delta
			if e.state.next <= 0.0:
				e.state.next = 0.16
				var m: Enemy = spawn(e, missile, e.position + Vector2(-0.4 * float(e.state.side), -1.3) * e.def.radius, Vector2.ZERO)
				m.state.a = -PI / 2.0
				combat.fx.sparks(m.position, FoeArt.HOT, 6, 0.8)
			if t <= 0.0:
				rest(e)
		&"slash":
			e.vel = e.aim * dash
			shift(e, e.vel * delta)
			var tip: Vector2 = e.position + e.aim * e.def.radius * 3.2
			FoeKit.hurt_line(combat, e.position, tip, 20.0)
			if t <= 0.0:
				e.vel *= 0.2
				rest(e)


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var mode: StringName = e.state.get("mode", &"rest")
	if mode == &"aim_slash":
		FoeKit.aim_line(e, Vector2.ZERO, e.aim * 560.0, e.tell, Color("#7fe3ff"))
	for i: int in 3:  # a cape
		FoeArt.leaf(e, Vector2(-0.35 * s, -0.35) * r, (PI if s > 0.0 else 0.0) - s * (0.75 - i * 0.28) + 0.12 * sin(t * 6.0 + i), r * 2.1, r * 0.8, Color("#c23a4e").darkened(0.12 * i))
	FoeArt.trooper(e, Vector2.ZERO, r, s, col, Color("#ff4f5e").lerp(Color.WHITE, e.tell), t, not TrooperBrain.posted(e))
	for x: float in [-0.52, 0.5]:  # shoulder plates
		FoeKit.disc(e, Vector2(x * s, -0.42) * r, r * 0.3, col.lightened(0.2), 4.0)
	FoeArt.box(e, Vector2(-0.45 * s, -1.05) * r, Vector2(0.42, 0.28) * r, FoeArt.STEEL, 0.25 * s, 4.0)  # the rack
	for i: int in 3:
		e.draw_circle(Vector2((-0.68 + i * 0.24) * s, -1.12 + i * 0.05) * r, r * 0.09, FoeKit.blink(Color("#e8483c"), e.tell if mode == &"aim_missiles" else 0.0))
	e.draw_line(Vector2(0.08 * s, -1.28) * r, Vector2(0.08 * s, -1.75) * r, Color("#c23a4e"), r * 0.18)
	if mode in [&"slash", &"aim_slash"]:
		var a: float = e.aim.angle() if mode == &"slash" else lerp_angle(-PI / 2.0 - s * 0.9, e.aim.angle(), 0.0)
		var hand: Vector2 = Vector2(0.4 * s, 0.0) * r + (e.aim * r * 0.4 if mode == &"slash" else Vector2.ZERO)
		FoeKit.poly(e, FoeArt.put([Vector2(0, -0.12), Vector2(2.5, -0.16), Vector2(3.0, 0.05), Vector2(0, 0.14)], hand, a, r, s), Color("#c8f4ff"), 4.0)
		FoeKit.disc(e, hand, r * 0.18, col, 3.0)
	else:
		var aim: float = e.aim.angle() if mode != &"rest" else (Combat.current.player.position - e.position).angle()
		var hip: Vector2 = Vector2(0.2 * s, 0.1) * r - Vector2.from_angle(aim) * r * 0.25 * float(e.state.get("kick", 0.0))
		FoeKit.poly(e, FoeArt.put([Vector2(-0.7, -0.2), Vector2(0.9, -0.24), Vector2(0.9, -0.14), Vector2(1.9, -0.12), Vector2(1.9, 0.1), Vector2(0.9, 0.14), Vector2(0.3, 0.55), Vector2(0.0, 0.55), Vector2(-0.7, 0.24)], hip, aim, r, s), FoeArt.STEEL_LIGHT, 4.0)
	return true
