@tool
class_name TrooperBrain
extends CycleBrain
## The Fleet. A soldier with a jet pack, always side-on to you. What it does depends on its `kit`: a rifle's burst, grenades in an arc, or a sniper's
## one long shot down a line you can see. With `post` in its state it stands there (a gunship's deck) instead of flying.

enum Kit { RIFLE, GRENADES, SNIPER }

@export var kit: Kit = Kit.RIFLE
@export_range(1, 30, 1) var burst: int = 4
@export_range(0.01, 2, 0.01, "suffix:s") var gap: float = 0.1
@export_range(0, 1, 0.01, "suffix:rad") var spread: float = 0.05


func draw_reach() -> float:
	return 2200.0 if kit == Kit.SNIPER else 40.0


## Standing on something that carries it.
static func posted(e: Enemy) -> bool:
	return is_instance_valid(e.state.get("ride")) and (e.state.ride as Enemy).alive()


## Puts it at `off` from `ride`, standing there till that's gone.
static func post(e: Enemy, ride: Enemy, off: Vector2) -> void:
	e.set_meta(&"ride", ride)
	e.set_meta(&"off", off)


func always(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	FoeKit.turn_to(e, to.x, delta)
	e.state.kick = move_toward(float(e.state.get("kick", 0.0)), 0.0, delta * 8.0)
	if e.has_meta(&"ride") and not e.state.has("ride"):
		e.state.ride = e.get_meta(&"ride")
	if posted(e):
		e.position = (e.state.ride as Enemy).position + (e.get_meta(&"off") as Vector2)
		e.vel = Vector2.ZERO


func cruise(e: Enemy, combat: Combat, to: Vector2, delta: float) -> void:
	if posted(e):
		return
	var side: float = -FoeArt.side_of(to)
	var want: Vector2 = to + Vector2(side * keep, sin(e.clock * 0.9 + e.home.x) * 130.0)  # (beside you, level or near it)
	e.vel += (want * 3.0).limit_length(speed * 4.0) * delta
	Motions.separate(e, combat.enemies, 110.0, 900.0, delta)
	Motions.cap(e, speed, 1.0)


func winding(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 5.0, delta)
	if kit != Kit.SNIPER or e.tell < 0.78:
		e.aim = to.normalized()
	if kit == Kit.SNIPER:
		e.state.len = FoeKit.beam_length(FoeKit.solids_of(e), e.position, e.aim, 2200.0)


func begin(e: Enemy, combat: Combat, to: Vector2) -> float:
	match kit:
		Kit.SNIPER:
			e.state.shine = 1.0
			FoeKit.hurt_line(combat, e.position, e.position + e.aim * float(e.state.len), 9.0, 2.0)
			combat.zones.add({ "kind": &"ray", "at": e.position + e.aim * e.def.radius * 2.0, "b": e.position + e.aim * float(e.state.len), "life": 0.22 })
			e.vel -= e.aim * 500.0
			e.state.kick = 1.0
			combat.add_shake(4.0)
			Sfx.play(&"release_full", e.position)
			return 0.0
		Kit.GRENADES:
			for i: int in burst:
				var time: float = 0.8 + 0.16 * i
				e.shoot(shot, Vector2(to.x / time, to.y / time - 0.5 * shot.gravity * time) + Vector2((i - 1) * 40.0, 0))
			e.state.kick = 1.0
			return 0.0
	return gap * burst


func act(e: Enemy, _combat: Combat, to: Vector2, delta: float) -> void:
	Motions.brake(e, 2.0, delta)
	e.aim = e.aim.slerp(to.normalized(), minf(1.0, 3.0 * delta)).normalized()
	for i: int in burst:
		if passes(e, gap * (i + 0.5), delta):
			e.shoot(shot, e.aim.rotated(randf_range(-spread, spread)) * shot_speed, e.aim * e.def.radius * 1.8)
			e.state.kick = 1.0


func draw(e: Enemy, col: Color, _ink: Color, t: float) -> bool:
	var r: float = e.def.radius
	var s: float = e.state.get("side", 1.0)
	var aim: Vector2 = (Combat.current.player.position - e.position).normalized() if not busy(e) and e.tell <= 0.0 else e.aim
	if kit == Kit.SNIPER and e.tell > 0.0:
		FoeKit.aim_line(e, aim * r, aim * float(e.state.get("len", 0.0)), e.tell, Color("#ff4f5e"))
	FoeArt.trooper(e, Vector2.ZERO, r, s, col, Color("#ff4f5e").lerp(Color.WHITE, e.tell) if kit != Kit.SNIPER else Color("#7fe3ff"), t, not posted(e))
	var hip: Vector2 = Vector2(0.15 * s, -0.02) * r - aim * r * 0.4 * float(e.state.get("kick", 0.0))
	var a: float = aim.angle()
	var steel: Color = FoeKit.blink(FoeArt.STEEL_LIGHT, e.tell)
	match kit:
		Kit.RIFLE:
			FoeKit.poly(e, FoeArt.put([Vector2(-0.6, -0.18), Vector2(1.7, -0.14), Vector2(1.7, 0.1), Vector2(0.5, 0.14), Vector2(0.4, 0.5), Vector2(0.1, 0.5), Vector2(0.05, 0.16), Vector2(-0.6, 0.3)], hip, a, r, s), steel, 3.0)
		Kit.GRENADES:
			FoeKit.poly(e, FoeArt.put([Vector2(-0.6, -0.36), Vector2(1.3, -0.42), Vector2(1.3, 0.3), Vector2(-0.6, 0.24)], hip, a - 0.5 * s, r, s), steel, 3.0)
			FoeKit.disc(e, hip + Vector2.from_angle(a - 0.5 * s) * r * 0.3 + Vector2(0, r * 0.3), r * 0.32, col.darkened(0.3), 3.0)
		Kit.SNIPER:
			FoeKit.poly(e, FoeArt.put([Vector2(-0.9, -0.12), Vector2(2.9, -0.09), Vector2(2.9, 0.06), Vector2(0.3, 0.14), Vector2(-0.9, 0.3)], hip, a, r, s), steel, 3.0)
			FoeKit.poly(e, FoeArt.put([Vector2(0.0, -0.4), Vector2(0.8, -0.4), Vector2(0.8, -0.14), Vector2(0.0, -0.14)], hip, a, r, s), FoeKit.INK, 2.0)
	FoeKit.limb(e, [Vector2(0.0, -0.25) * r, hip + aim * r * 0.55], r * 0.16, r * 0.14, col.darkened(0.2))
	return true
